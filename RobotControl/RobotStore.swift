import Foundation
import Network
import SwiftUI

@MainActor
final class RobotStore: ObservableObject {
    @AppStorage("robotControl.demoMode") var demoMode: Bool = true
    @AppStorage("robotControl.macHost") var macHost: String = "192.168.178.88"
    @AppStorage("robotControl.fairinoPort") var fairinoPort: Int = 8010
    @AppStorage("robotControl.lerobotPort") var lerobotPort: Int = 8000

    @Published var states: [RobotID: RobotStateSnapshot] = [
        .fr3Dual: RobotStateSnapshot(
            joints: [0, -25, 65, -40, 85, 0],
            homePose: [0, -25, 65, -40, 85, 0],
            tipXYZ: [380, 0, 290],
            dexterity: 0.81
        ),
        .myCobot: RobotStateSnapshot(
            joints: [10, -20, 45, -25, 0, 15],
            homePose: [0, 0, 0, 0, 0, 0],
            tipXYZ: [215, 38, 175],
            dexterity: 0.68
        ),
        .so101: RobotStateSnapshot(
            joints: [0, -35, 70, -20, 0, 20],
            homePose: [0, -35, 70, -20, 0, 20],
            tipXYZ: [190, 0, 140],
            dexterity: 0.74
        ),
    ]

    @Published var recordings: [RobotID: [SavedRecording]] = [
        .fr3Dual: [
            SavedRecording(id: "demo-fr3-wave", name: "Dual Wave", durationSec: 4.2, sampleCount: 126, frames: [[0, -20, 55, -35, 80, 0], [18, -32, 70, -25, 72, 20], [-18, -22, 60, -40, 88, 0]]),
        ],
        .myCobot: [
            SavedRecording(id: "demo-mc-pick", name: "Table Pick", durationSec: 5.0, sampleCount: 150, frames: [[0, 0, 0, 0, 0, 0], [15, -38, 52, -14, 0, 45], [15, -18, 25, -10, 0, 10]]),
        ],
        .so101: [
            SavedRecording(id: "demo-so-cube", name: "Cube Transfer", durationSec: 3.8, sampleCount: 114, frames: [[0, -35, 70, -20, 0, 20], [28, -50, 80, -15, 0, 65], [-28, -42, 65, -25, 0, 15]]),
        ],
    ]

    @Published var jogSpeedDegPerSec: Double = 12.0
    @Published var playbackSpeed: Double = 1.0
    @Published var playbackLoop: Bool = false
    @Published var selectedTeleopSource: [RobotID: TeleopSource] = [
        .fr3Dual: .quest,
        .myCobot: .quest,
        .so101: .leader,
    ]
    @Published var vlaBackend: VLABackend = .roboticsPlugin
    @Published var vlaDryRun: Bool = false
    @Published var vlaPrompt: String = "Stack all 3 cubes"
    @Published var lastActionBanner: String? = nil
    @Published var discoveredMacs: [DiscoveredMac] = []
    @Published var connectedMacName: String? = nil

    let bonjour = BonjourDiscovery()
    private var pathMonitor: NWPathMonitor?
    private var lastNetworkKey = ""
    private var pollTimer: Timer?
    private var jogTimer: Timer?
    private var recordTimer: Timer?
    private var playTimer: Timer?
    private var vlaTimer: Timer?
    private var activeJog: (robot: RobotID, jointIndex: Int, direction: Double)? = nil
    private var recordBuffer: [[Double]] = []
    private var recordingRobot: RobotID? = nil
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 1.5
        config.timeoutIntervalForResource = 2.0
        self.session = URLSession(configuration: config)
        startBonjour()
        startNetworkMonitor()
        startPolling()
    }

    private func startNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let key = "\(path.status)-\(path.availableInterfaces.map(\.name).joined(separator: ","))"
            Task { @MainActor [weak self] in
                guard let self, key != self.lastNetworkKey else { return }
                self.lastNetworkKey = key
                if path.status == .satisfied {
                    self.startBonjour()
                    await self.refreshAll()
                }
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.larshetzellabs.robotcontrol.ios.net"))
        pathMonitor = monitor
    }

    func startBonjour() {
        bonjour.start { [weak self] mac in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.discoveredMacs = self.bonjour.discoveredMacs
                // Automatically switch to the Mac's new IP whenever Wi-Fi changed or backend was unreachable
                let isCurrentlyOffline = RobotID.allCases.allSatisfy { self.states[$0]?.status != .connected }
                if !self.demoMode && (self.macHost != mac.host || isCurrentlyOffline) {
                    await self.connect(to: mac)
                }
            }
        }
    }

    func connect(to mac: DiscoveredMac) async {
        macHost = mac.host
        fairinoPort = mac.fairinoPort
        lerobotPort = mac.lerobotPort
        connectedMacName = mac.name
        demoMode = false
        await refreshAll()
        showBanner("Connected to \(mac.name)")
    }

    var overallStatusText: String {
        if demoMode { return "DEMO" }
        let onlineCount = RobotID.allCases.filter { states[$0]?.status == .connected }.count
        return "\(onlineCount)/3 ONLINE"
    }

    var overallStatusColor: Color {
        if demoMode { return AppTheme.warn }
        let onlineCount = RobotID.allCases.filter { states[$0]?.status == .connected }.count
        if onlineCount == RobotID.allCases.count { return AppTheme.ok }
        return onlineCount > 0 ? AppTheme.warn : Color(white: 0.45)
    }

    func cameraURL(for id: RobotID) -> URL? {
        guard !demoMode, let base = baseURL(for: id) else { return nil }
        return base.appendingPathComponent("camera")
    }

    func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshAll()
            }
        }
        Task { await refreshAll() }
    }

    func refreshAll() async {
        if demoMode {
            for id in RobotID.allCases {
                var snap = states[id] ?? RobotStateSnapshot()
                snap.status = snap.isConnected ? .demo : .disconnected
                snap.rateHz = snap.isConnected ? 60.0 : 0.0
                states[id] = snap
            }
            return
        }
        await fetchFairinoState()
        await fetchLeRobotState()
    }

    private func baseURL(for id: RobotID) -> URL? {
        let host = macHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { return nil }
        let port = (id == .so101) ? lerobotPort : fairinoPort
        return URL(string: "http://\(host):\(port)")
    }

    private func fetchFairinoState() async {
        guard let url = baseURL(for: .fr3Dual)?.appendingPathComponent("state") else { return }
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                markOffline(.fr3Dual)
                markOffline(.myCobot)
                return
            }

            let mode = (json["mode"] as? String) ?? "Ready"
            let hz = (json["loop_hz"] as? Double) ?? (json["hz"] as? Double) ?? 60.0

            for (id, key) in [(RobotID.fr3Dual, "fr3_left"), (RobotID.myCobot, "mycobot")] {
                var snap = states[id] ?? RobotStateSnapshot()
                snap.status = .connected
                snap.modeText = mode
                snap.rateHz = hz
                if let arms = json["arms"] as? [String: Any],
                   let arm = arms[key] as? [String: Any] {
                    snap.isConnected = (arm["connected"] as? Bool) ?? snap.isConnected
                    if let q = arm["joints"] as? [Double], q.count >= 6 {
                        snap.joints = Array(q.prefix(6))
                    }
                }
                states[id] = snap
            }
        } catch {
            markOffline(.fr3Dual)
            markOffline(.myCobot)
        }
    }

    private func fetchLeRobotState() async {
        guard let url = baseURL(for: .so101)?.appendingPathComponent("state") else { return }
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                markOffline(.so101)
                return
            }

            var snap = states[.so101] ?? RobotStateSnapshot()
            snap.status = .connected
            snap.modeText = (json["mode"] as? String) ?? "Ready"
            snap.rateHz = (json["loop_hz"] as? Double) ?? (json["hz"] as? Double) ?? 60.0
            if let connected = json["follower_connected"] as? Bool {
                snap.isConnected = connected
            }
            if let q = json["joints"] as? [Double], q.count >= 6 {
                snap.joints = Array(q.prefix(6))
            }
            states[.so101] = snap
        } catch {
            markOffline(.so101)
        }
    }

    private func markOffline(_ id: RobotID) {
        var snap = states[id] ?? RobotStateSnapshot()
        snap.status = .disconnected
        snap.modeText = "Unreachable"
        snap.rateHz = 0
        states[id] = snap
    }

    // MARK: - Safety & Motion

    func stopAll() {
        stopJog()
        stopPlayback()
        stopVLALocal()
        if demoMode {
            for id in RobotID.allCases {
                var snap = states[id] ?? RobotStateSnapshot()
                snap.isJogging = false
                snap.isTeleopRunning = false
                snap.isVLARunning = false
                snap.isPlaying = false
                snap.vlaStatus = "Stopped"
                snap.modeText = "STOPPED"
                states[id] = snap
            }
            showBanner("STOP ALL executed")
            return
        }
        Task {
            await post(to: .fr3Dual, path: "stop", body: [:])
            await post(to: .so101, path: "stop", body: [:])
            showBanner("STOP ALL sent to Mac")
            await refreshAll()
        }
    }

    func stopRobot(_ id: RobotID) {
        stopJog()
        stopPlayback()
        stopVLALocal()
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isTeleopRunning = false
        snap.isVLARunning = false
        snap.isPlaying = false
        snap.modeText = "STOPPED"
        states[id] = snap
        if !demoMode {
            Task {
                await post(to: id, path: "stop", body: [:])
                await refreshAll()
            }
        }
        showBanner("\(id.shortName) stopped")
    }

    func goHome(_ id: RobotID) {
        stopJog()
        if demoMode {
            var snap = states[id] ?? RobotStateSnapshot()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) {
                snap.joints = snap.homePose
                snap.modeText = "Homed"
            }
            states[id] = snap
            showBanner("\(id.shortName) homed")
            return
        }
        Task {
            await post(to: id, path: "home", body: [:])
            showBanner("\(id.shortName) moving Home")
            await refreshAll()
        }
    }

    func teachHome(_ id: RobotID) {
        var snap = states[id] ?? RobotStateSnapshot()
        snap.homePose = snap.joints
        states[id] = snap
        if !demoMode {
            Task { await post(to: id, path: "home/set", body: [:]) }
        }
        showBanner("Current pose saved as Home")
    }

    func resetErrors(_ id: RobotID) {
        var snap = states[id] ?? RobotStateSnapshot()
        snap.lastError = nil
        snap.modeText = "Ready"
        states[id] = snap
        if !demoMode {
            Task { await post(to: id, path: "reset_error", body: [:]) }
        }
        showBanner("Errors cleared")
    }

    func selectRobotOnMac(_ id: RobotID) {
        guard !demoMode else { return }
        if id == .fr3Dual || id == .myCobot {
            let station = (id == .fr3Dual) ? "fairino_dual" : "mycobot_320"
            Task {
                await post(to: id, path: "station/select", body: ["station": station])
                await refreshAll()
            }
        } else {
            Task { await refreshAll() }
        }
    }

    func toggleSimConnection(_ id: RobotID) {
        let currentlyConnected = states[id]?.isConnected ?? false
        if demoMode {
            var snap = states[id] ?? RobotStateSnapshot()
            snap.isConnected = !currentlyConnected
            snap.status = snap.isConnected ? .demo : .disconnected
            snap.modeText = snap.isConnected ? "Ready" : "Disconnected"
            states[id] = snap
            return
        }

        Task {
            switch id {
            case .fr3Dual:
                if currentlyConnected {
                    await post(to: id, path: "disconnect/fr3_left", body: [:])
                    await post(to: id, path: "disconnect/fr3_right", body: [:])
                } else {
                    await post(to: id, path: "connect/fr3_left", body: ["mode": "sim", "endpoint": "sim://fr3_left"])
                    await post(to: id, path: "connect/fr3_right", body: ["mode": "sim", "endpoint": "sim://fr3_right"])
                }
            case .myCobot:
                if currentlyConnected {
                    await post(to: id, path: "disconnect/mycobot", body: [:])
                } else {
                    await post(to: id, path: "connect/mycobot", body: ["mode": "sim", "endpoint": "sim://mycobot320"])
                }
            case .so101:
                if currentlyConnected {
                    await post(to: id, path: "disconnect/follower", body: [:])
                } else {
                    await post(to: id, path: "connect/follower", body: ["mode": "sim"])
                }
            }
            await refreshAll()
        }
    }

    // MARK: - Jog & Hand Guiding

    func toggleHandGuiding(_ id: RobotID) {
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isHandGuiding.toggle()
        snap.modeText = snap.isHandGuiding ? "Drag-Teach / Free" : "Ready"
        states[id] = snap
        if !demoMode {
            let path = snap.isHandGuiding ? "torque/off" : "torque/on"
            Task { await post(to: id, path: path, body: [:]) }
        }
        showBanner(snap.isHandGuiding ? "Holding torque released" : "Pose locked")
    }

    func startJog(robot: RobotID, jointIndex: Int, direction: Double) {
        activeJog = (robot, jointIndex, direction)
        var snap = states[robot] ?? RobotStateSnapshot()
        snap.isJogging = true
        snap.modeText = "Jogging \(robot.jointLabels[jointIndex])"
        // Save & update FK
        applyFK(to: &snap, for: robot)
        states[robot] = snap

        if !demoMode {
            Task { await post(to: robot, path: "jog/start", body: ["joint": jointIndex]) }
        }

        jogTimer?.invalidate()
        jogTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepJog()
            }
        }
    }

    func stopJog() {
        jogTimer?.invalidate()
        jogTimer = nil
        guard let current = activeJog else { return }
        activeJog = nil

        var snap = states[current.robot] ?? RobotStateSnapshot()
        snap.isJogging = false
        snap.modeText = "Ready"
        states[current.robot] = snap

        if !demoMode {
            Task { await post(to: current.robot, path: "jog/end", body: [:]) }
        }
    }

    private func stepJog() {
        guard let current = activeJog else { return }
        let delta = current.direction * jogSpeedDegPerSec * 0.05
        var snap = states[current.robot] ?? RobotStateSnapshot()
        guard current.jointIndex < snap.joints.count else { return }
        snap.joints[current.jointIndex] = min(175, max(-175, snap.joints[current.jointIndex] + delta))
        states[current.robot] = snap

        if !demoMode {
            Task {
                await post(to: current.robot, path: "jog/move", body: [
                    "joint": current.jointIndex,
                    "delta": delta,
                    "speed": jogSpeedDegPerSec,
                ])
            }
        }
    }

    // MARK: - Teleop

    func toggleTeleop(_ id: RobotID) {
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isTeleopRunning.toggle()
        let src = selectedTeleopSource[id] ?? .quest
        snap.modeText = snap.isTeleopRunning ? "Teleop: \(src.title)" : "Ready"
        states[id] = snap
        if !demoMode {
            let path = snap.isTeleopRunning ? "start" : "stop"
            Task { await post(to: id, path: path, body: ["source": src.rawValue]) }
        }
        showBanner(snap.isTeleopRunning ? "Teleop started" : "Teleop stopped")
    }

    // MARK: - Record & Replay

    func startRecording(_ id: RobotID) {
        recordingRobot = id
        recordBuffer = []
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isRecording = true
        snap.modeText = "Recording…"
        states[id] = snap

        if !demoMode {
            Task { await post(to: id, path: "record/start", body: [:]) }
        }

        recordTimer?.invalidate()
        recordTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let r = self.recordingRobot, let q = self.states[r]?.joints else { return }
                self.recordBuffer.append(q)
            }
        }
    }

    func stopAndSaveRecording(_ id: RobotID, name: String) {
        recordTimer?.invalidate()
        recordTimer = nil
        recordingRobot = nil
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isRecording = false
        snap.modeText = "Ready"
        states[id] = snap

        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Motion \( (recordings[id]?.count ?? 0) + 1 )"
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        let frames = recordBuffer.isEmpty ? [snap.joints] : recordBuffer
        let rec = SavedRecording(
            id: UUID().uuidString,
            name: cleanName,
            durationSec: max(0.5, Double(frames.count) * 0.1),
            sampleCount: frames.count * 3,
            frames: frames
        )
        recordings[id, default: []].insert(rec, at: 0)
        recordBuffer = []

        if !demoMode {
            Task { await post(to: id, path: "record/stop", body: ["name": cleanName]) }
        }
        showBanner("Saved '\(cleanName)'")
    }

    func discardRecording(_ id: RobotID) {
        recordTimer?.invalidate()
        recordTimer = nil
        recordingRobot = nil
        recordBuffer = []
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isRecording = false
        snap.modeText = "Ready"
        states[id] = snap
        if !demoMode {
            Task { await post(to: id, path: "record/cancel", body: [:]) }
        }
        showBanner("Recording discarded")
    }

    func playRecording(_ id: RobotID, recording: SavedRecording) {
        stopPlayback()
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isPlaying = true
        snap.playingRecordingID = recording.id
        snap.playProgress = 0
        snap.modeText = "Playing: \(recording.name)"
        states[id] = snap

        if !demoMode {
            Task {
                await post(to: id, path: "play/start", body: [
                    "name": recording.name,
                    "speed": playbackSpeed,
                    "loop": playbackLoop,
                ])
            }
        }

        var step = 0
        let total = max(1, recording.frames.count)
        let interval = max(0.04, 0.12 / playbackSpeed)
        playTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if step >= total {
                    if self.playbackLoop {
                        step = 0
                    } else {
                        self.stopPlayback()
                        return
                    }
                }
                var s = self.states[id] ?? RobotStateSnapshot()
                withAnimation(.linear(duration: interval)) {
                    s.joints = recording.frames[step]
                    self.applyFK(to: &s, for: id)
                    s.playProgress = Double(step + 1) / Double(total)
                }
                self.states[id] = s
                step += 1
            }
        }
    }

    func stopPlayback() {
        playTimer?.invalidate()
        playTimer = nil
        for id in RobotID.allCases {
            if states[id]?.isPlaying == true {
                var snap = states[id] ?? RobotStateSnapshot()
                snap.isPlaying = false
                snap.playingRecordingID = nil
                snap.playProgress = 0
                snap.modeText = "Ready"
                states[id] = snap
                if !demoMode {
                    Task { await post(to: id, path: "play/stop", body: [:]) }
                }
            }
        }
    }

    func deleteRecording(_ id: RobotID, recording: SavedRecording) {
        recordings[id]?.removeAll { $0.id == recording.id }
    }

    // MARK: - VLA

    func toggleVLA(_ id: RobotID) {
        let currentlyRunning = states[id]?.isVLARunning ?? false
        if currentlyRunning {
            stopVLALocal()
            var snap = states[id] ?? RobotStateSnapshot()
            snap.isVLARunning = false
            snap.vlaStatus = "Stopped"
            snap.modeText = "Ready"
            states[id] = snap
            if !demoMode {
                Task { await post(to: id, path: "vla/stop", body: [:]) }
            }
            showBanner("VLA stopped")
            return
        }

        let prompt = vlaPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Stack all 3 cubes"
            : vlaPrompt.trimmingCharacters(in: .whitespacesAndNewlines)

        if !demoMode {
            var snap = states[id] ?? RobotStateSnapshot()
            snap.isVLARunning = true
            snap.vlaStatus = "Planning on Mac (\(vlaBackend.title))…"
            snap.modeText = "VLA Planning"
            states[id] = snap

            Task {
                let payload: [String: Any] = [
                    "backend": vlaBackend.rawValue,
                    "task": prompt,
                    "dry_run": vlaDryRun,
                    "speed": 36.0,
                ]
                let loadErr = await postWithError(to: id, path: "vla/load", body: payload)
                if let loadErr {
                    var s = states[id] ?? RobotStateSnapshot()
                    s.isVLARunning = false
                    s.vlaStatus = "Error: \(loadErr)"
                    s.modeText = "Ready"
                    states[id] = s
                    showBanner("VLA load failed")
                    return
                }
                let startErr = await postWithError(to: id, path: "vla/start", body: payload)
                var s = states[id] ?? RobotStateSnapshot()
                if let startErr {
                    s.isVLARunning = false
                    s.vlaStatus = "Error: \(startErr)"
                    s.modeText = "Ready"
                    showBanner("VLA start failed")
                } else {
                    s.isVLARunning = true
                    s.vlaStatus = "Running on Mac: \"\(prompt)\""
                    s.modeText = vlaDryRun ? "VLA (Dry Run)" : "VLA Running"
                    showBanner("VLA running on Mac")
                }
                states[id] = s
                await refreshAll()
            }
            return
        }

        // Offline / Demo Mode: real multi-step 3D VLA trajectory execution
        startLocalVLA(id: id, prompt: prompt)
    }

    private func stopVLALocal() {
        vlaTimer?.invalidate()
        vlaTimer = nil
    }

    private func startLocalVLA(id: RobotID, prompt: String) {
        stopJog()
        stopPlayback()
        stopVLALocal()

        let plan = buildLocalVLAPlan(for: id, prompt: prompt)
        var snap = states[id] ?? RobotStateSnapshot()
        snap.isVLARunning = true
        snap.modeText = vlaDryRun ? "VLA Dry Run" : "VLA Executing"
        snap.vlaStatus = "Step 1/\(plan.count) · \(plan.first?.label ?? "Starting")"
        states[id] = snap
        showBanner(vlaDryRun ? "VLA Dry Run started" : "VLA executing in 3D Sim")

        var phaseIdx = 0
        var subStep = 0
        let subStepsPerPhase = 24
        var startJoints = snap.joints

        vlaTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard phaseIdx < plan.count else {
                    self.stopVLALocal()
                    var doneSnap = self.states[id] ?? RobotStateSnapshot()
                    doneSnap.isVLARunning = false
                    doneSnap.modeText = "Ready"
                    doneSnap.vlaStatus = "Completed ✓ (\(plan.count) steps · \"\(prompt)\")"
                    self.states[id] = doneSnap
                    self.showBanner("VLA task completed ✓")
                    return
                }

                let phase = plan[phaseIdx]
                let t = Double(subStep + 1) / Double(subStepsPerPhase)
                // Smoothstep ease-in-out
                let ease = t * t * (3.0 - 2.0 * t)

                var s = self.states[id] ?? RobotStateSnapshot()
                s.vlaStatus = "Step \(phaseIdx + 1)/\(plan.count) · \(phase.label)"
                if !self.vlaDryRun {
                    var nextQ = startJoints
                    for j in 0..<min(startJoints.count, phase.target.count) {
                        nextQ[j] = startJoints[j] + (phase.target[j] - startJoints[j]) * ease
                    }
                    s.joints = nextQ
                    self.applyFK(to: &s, for: id)
                }
                self.states[id] = s

                subStep += 1
                if subStep >= subStepsPerPhase {
                    startJoints = self.vlaDryRun ? startJoints : phase.target
                    subStep = 0
                    phaseIdx += 1
                }
            }
        }
    }

    private func buildLocalVLAPlan(for id: RobotID, prompt: String) -> [(label: String, target: [Double])] {
        let lower = prompt.lowercased()
        let home = states[id]?.homePose ?? [0, -25, 65, -40, 85, 0]

        if lower.contains("wave") || lower.contains("wink") {
            return [
                ("Raise arm", [0, -10, 35, -25, 0, 40]),
                ("Wave left", [-28, -8, 30, -20, 35, 55]),
                ("Wave right", [28, -8, 30, -20, -35, 55]),
                ("Wave left", [-24, -10, 35, -22, 30, 55]),
                ("Return home", home),
            ]
        }

        if lower.contains("inspect") || lower.contains("schau") {
            return [
                ("Approach workpiece", [0, -45, 78, -32, 0, 35]),
                ("Orbit left", [-20, -42, 74, -30, 20, 35]),
                ("Orbit right", [20, -42, 74, -30, -20, 35]),
                ("Return home", home),
            ]
        }

        let targetYaw: Double = lower.contains("red") || lower.contains("rot") ? -24
            : (lower.contains("blue") || lower.contains("blau") ? 24 : 0)
        let colorName = lower.contains("red") || lower.contains("rot") ? "red cube"
            : (lower.contains("blue") || lower.contains("blau") ? "blue cube" : "green cube")

        if lower.contains("stack") || lower.contains("stapel") {
            return [
                ("Hover over red cube", [-24, -38, 72, -34, 0, 65]),
                ("Grasp red cube", [-24, -58, 92, -34, 0, -20]),
                ("Lift red cube", [-24, -26, 58, -32, 0, -20]),
                ("Move above blue cube", [24, -30, 62, -32, 0, -20]),
                ("Place on stack & release", [24, -50, 82, -32, 0, 65]),
                ("Return home", home),
            ]
        }

        return [
            ("Approach \(colorName)", [targetYaw, -38, 70, -32, 0, 65]),
            ("Descend & grasp \(colorName)", [targetYaw, -58, 92, -34, 0, -20]),
            ("Lift \(colorName)", [targetYaw, -24, 54, -30, 0, -20]),
            ("Move to drop zone", [-targetYaw * 0.6, -34, 66, -32, 0, -20]),
            ("Release \(colorName)", [-targetYaw * 0.6, -50, 82, -32, 0, 65]),
            ("Return home", home),
        ]
    }

    private func postWithError(to id: RobotID, path: String, body: [String: Any]) async -> String? {
        guard let url = baseURL(for: id)?.appendingPathComponent(path) else { return "Invalid Mac URL" }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let err = json["error"] as? String {
                    return err
                }
                return "HTTP \(http.statusCode)"
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    func autoDiscoverMac() async -> (found: Bool, message: String) {
        let candidates = Array(NSOrderedSet(array: [
            macHost.trimmingCharacters(in: .whitespacesAndNewlines),
            "192.168.178.88",
            "MacBook-Pro.local",
            "127.0.0.1",
        ].filter { !$0.isEmpty })) as? [String] ?? []

        for host in candidates {
            let fURL = URL(string: "http://\(host):\(fairinoPort)/state")
            let lURL = URL(string: "http://\(host):\(lerobotPort)/state")
            var fOk = false
            var lOk = false

            if let fURL, let (_, resp) = try? await session.data(from: fURL) {
                fOk = (resp as? HTTPURLResponse)?.statusCode == 200
            }
            if let lURL, let (_, resp) = try? await session.data(from: lURL) {
                lOk = (resp as? HTTPURLResponse)?.statusCode == 200
            }

            if fOk || lOk {
                macHost = host
                demoMode = false
                await refreshAll()
                return (true, "Connected to \(host) (:\(fairinoPort) \(fOk ? "OK" : "—"), :\(lerobotPort) \(lOk ? "OK" : "—"))")
            }
        }
        return (false, "No Mac backend found on LAN. Open robotControl on Mac (with --host 0.0.0.0) or keep Demo Mode on.")
    }

    func updateFK(for id: RobotID) {
        guard var snap = states[id] else { return }
        applyFK(to: &snap, for: id)
        states[id] = snap
    }

    private func applyFK(to snap: inout RobotStateSnapshot, for id: RobotID) {
        guard snap.joints.count >= 3 else { return }
        let (l1, l2): (Double, Double) = {
            switch id {
            case .fr3Dual: return (145, 130)
            case .myCobot: return (125, 110)
            case .so101: return (110, 100)
            }
        }()
        let yaw = snap.joints[0] * .pi / 180
        let q1 = snap.joints[1] * .pi / 180
        let q2 = snap.joints[2] * .pi / 180
        let r = l1 * cos(q1) + l2 * cos(q1 + q2)
        let z = l1 * sin(q1) + l2 * sin(q1 + q2)
        snap.tipXYZ = [r * cos(yaw), r * sin(yaw), max(0, z + 90)]
        // Simple dexterity proxy based on |sin(q2)|
        snap.dexterity = min(0.99, max(0.08, abs(sin(q2)) * 0.85 + 0.12))
    }

    func testConnection() async -> String {
        guard let host = baseURL(for: .fr3Dual) else { return "Invalid host" }
        var fOk = false
        var lOk = false

        if let (_, resp) = try? await session.data(from: host.appendingPathComponent("state")) {
            fOk = (resp as? HTTPURLResponse)?.statusCode == 200
        }
        if let lURL = baseURL(for: .so101)?.appendingPathComponent("state"),
           let (_, resp) = try? await session.data(from: lURL) {
            lOk = (resp as? HTTPURLResponse)?.statusCode == 200
        }
        await refreshAll()
        return "Port \(fairinoPort): \(fOk ? "OK" : "Offline") · Port \(lerobotPort): \(lOk ? "OK" : "Offline")"
    }

    private func post(to id: RobotID, path: String, body: [String: Any]) async {
        guard let url = baseURL(for: id)?.appendingPathComponent(path) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        _ = try? await session.data(for: request)
    }

    private func showBanner(_ text: String) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            lastActionBanner = text
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            if self?.lastActionBanner == text {
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.lastActionBanner = nil
                }
            }
        }
    }
}
