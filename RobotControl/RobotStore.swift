import Foundation
import SwiftUI

@MainActor
final class RobotStore: ObservableObject {
    @AppStorage("robotControl.demoMode") var demoMode: Bool = true
    @AppStorage("robotControl.macHost") var macHost: String = "192.168.178.20"
    @AppStorage("robotControl.fairinoPort") var fairinoPort: Int = 8010
    @AppStorage("robotControl.lerobotPort") var lerobotPort: Int = 8000

    @Published var states: [RobotID: RobotStateSnapshot] = [
        .fr3Dual: RobotStateSnapshot(joints: [0, -25, 65, -40, 85, 0], homePose: [0, -25, 65, -40, 85, 0]),
        .myCobot: RobotStateSnapshot(joints: [10, -20, 45, -25, 0, 15], homePose: [0, 0, 0, 0, 0, 0]),
        .so101: RobotStateSnapshot(joints: [0, -35, 70, -20, 0, 20], homePose: [0, -35, 70, -20, 0, 20]),
    ]

    @Published var jogSpeedDegPerSec: Double = 12.0
    @Published var lastActionBanner: String? = nil

    private var pollTimer: Timer?
    private var jogTimer: Timer?
    private var activeJog: (robot: RobotID, jointIndex: Int, direction: Double)? = nil
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 1.5
        config.timeoutIntervalForResource = 2.0
        self.session = URLSession(configuration: config)
        startPolling()
    }

    var overallStatusText: String {
        if demoMode { return "DEMO MODE" }
        let onlineCount = RobotID.allCases.filter { states[$0]?.status == .connected }.count
        return "\(onlineCount)/3 ONLINE"
    }

    var overallStatusColor: Color {
        if demoMode { return AppTheme.warn }
        let onlineCount = RobotID.allCases.filter { states[$0]?.status == .connected }.count
        if onlineCount == RobotID.allCases.count { return AppTheme.ok }
        return onlineCount > 0 ? AppTheme.warn : Color(white: 0.45)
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
                if snap.isConnected && !snap.isJogging && snap.modeText == "Stopped" {
                    snap.modeText = "Ready"
                }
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

            // FR3 Dual-Arm
            var fr3Snap = states[.fr3Dual] ?? RobotStateSnapshot()
            fr3Snap.status = .connected
            fr3Snap.modeText = mode
            fr3Snap.rateHz = hz
            if let arms = json["arms"] as? [String: Any],
               let left = arms["fr3_left"] as? [String: Any] {
                fr3Snap.isConnected = (left["connected"] as? Bool) ?? fr3Snap.isConnected
                if let q = left["joints"] as? [Double], q.count >= 6 {
                    fr3Snap.joints = Array(q.prefix(6))
                }
            }
            states[.fr3Dual] = fr3Snap

            // myCobot 320 Pi
            var mcSnap = states[.myCobot] ?? RobotStateSnapshot()
            mcSnap.status = .connected
            mcSnap.modeText = mode
            mcSnap.rateHz = hz
            if let arms = json["arms"] as? [String: Any],
               let mc = arms["mycobot"] as? [String: Any] {
                mcSnap.isConnected = (mc["connected"] as? Bool) ?? mcSnap.isConnected
                if let q = mc["joints"] as? [Double], q.count >= 6 {
                    mcSnap.joints = Array(q.prefix(6))
                }
            }
            states[.myCobot] = mcSnap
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

    // MARK: - Actions

    func stopAll() {
        stopJog()
        if demoMode {
            for id in RobotID.allCases {
                var snap = states[id] ?? RobotStateSnapshot()
                snap.isJogging = false
                snap.modeText = "STOPPED"
                states[id] = snap
            }
            showBanner("STOP ALL sent (Demo)")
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
        if demoMode {
            var snap = states[id] ?? RobotStateSnapshot()
            snap.isJogging = false
            snap.modeText = "STOPPED"
            states[id] = snap
            showBanner("\(id.name) stopped")
            return
        }
        Task {
            await post(to: id, path: "stop", body: [:])
            await refreshAll()
        }
    }

    func goHome(_ id: RobotID) {
        stopJog()
        if demoMode {
            var snap = states[id] ?? RobotStateSnapshot()
            withAnimation(.easeInOut(duration: 0.35)) {
                snap.joints = snap.homePose
                snap.modeText = "Homed"
            }
            states[id] = snap
            showBanner("\(id.name) homed (Demo)")
            return
        }
        Task {
            await post(to: id, path: "home", body: [:])
            showBanner("\(id.name) moving Home")
            await refreshAll()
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

    func startJog(robot: RobotID, jointIndex: Int, direction: Double) {
        activeJog = (robot, jointIndex, direction)
        var snap = states[robot] ?? RobotStateSnapshot()
        snap.isJogging = true
        snap.modeText = "Jogging \(robot.jointLabels[jointIndex])"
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

        if demoMode {
            snap.joints[current.jointIndex] = min(175, max(-175, snap.joints[current.jointIndex] + delta))
            states[current.robot] = snap
        } else {
            snap.joints[current.jointIndex] = min(175, max(-175, snap.joints[current.jointIndex] + delta))
            states[current.robot] = snap
            Task {
                await post(to: current.robot, path: "jog/move", body: [
                    "joint": current.jointIndex,
                    "delta": delta,
                    "speed": jogSpeedDegPerSec,
                ])
            }
        }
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
        lastActionBanner = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            if self?.lastActionBanner == text {
                self?.lastActionBanner = nil
            }
        }
    }
}
