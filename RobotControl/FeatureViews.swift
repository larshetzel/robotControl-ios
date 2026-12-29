import SwiftUI

// MARK: - Teleoperation

struct TeleopSectionView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    private var selectedSource: TeleopSource {
        store.selectedTeleopSource[robot] ?? robot.teleopSources.first ?? .quest
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardContainer {
                SectionLabel(title: "TELEOP SOURCE", trailing: snapshot.isTeleopRunning ? "ACTIVE" : "IDLE")

                VStack(spacing: 6) {
                    ForEach(robot.teleopSources) { src in
                        let isSelected = selectedSource == src
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                store.selectedTeleopSource[robot] = src
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: src.icon)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(isSelected ? .black : .white)
                                    .frame(width: 28, height: 28)
                                    .background(isSelected ? Color.white : AppTheme.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                                Text(src.title)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(.white)

                                Spacer()

                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                    .foregroundColor(isSelected ? .white : Color(white: 0.32))
                            }
                            .padding(10)
                            .background(isSelected ? AppTheme.surfaceElevated : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(isSelected ? Color.white.opacity(0.45) : AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    store.toggleTeleop(robot)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: snapshot.isTeleopRunning ? "stop.fill" : "play.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(snapshot.isTeleopRunning ? "Stop Teleop" : "Start Teleop")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundColor(snapshot.isTeleopRunning ? .white : .black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(snapshot.isTeleopRunning ? AppTheme.danger : Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            CardContainer {
                SectionLabel(title: "CONTROLS HINT")
                Text(hintText(for: selectedSource))
                    .font(.system(size: 12))
                    .foregroundColor(AppTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func hintText(for source: TeleopSource) -> String {
        switch source {
        case .leader:
            return "Follows the physical SO-101 leader arm with a smooth startup ramp. Clear the workspace before starting."
        case .mirror:
            return "Put FR3 Left or Right into Drag-Teach mode to smoothly mirror its motion to the opposite arm."
        case .quest:
            return "Hold the Meta Quest squeeze button as a deadman switch and pull the trigger to close the gripper."
        case .hand:
            return "Tracks your hand from the Mac webcam to guide the end-effector in real time."
        }
    }
}

// MARK: - Record & Replay

struct RecordReplaySectionView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore
    @State private var newName: String = ""

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    private var items: [SavedRecording] {
        store.recordings[robot] ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardContainer {
                SectionLabel(title: "RECORD MOTION", trailing: snapshot.isRecording ? "REC 30 Hz" : "READY")

                TextField("Motion name (optional)", text: $newName)
                    .font(.system(size: 13.5))
                    .foregroundColor(.white)
                    .padding(11)
                    .background(AppTheme.surfaceElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                if snapshot.isRecording {
                    HStack(spacing: 8) {
                        Button {
                            store.stopAndSaveRecording(robot, name: newName)
                            newName = ""
                        } label: {
                            Label("Stop & Save", systemImage: "square.and.arrow.down")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 42)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(PressScaleButtonStyle())

                        Button {
                            store.discardRecording(robot)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(AppTheme.dangerBright)
                                .frame(width: 44, height: 42)
                                .background(AppTheme.surfaceElevated)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                } else {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        store.startRecording(robot)
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(AppTheme.dangerBright)
                                .frame(width: 9, height: 9)
                            Text("Start Recording")
                                .font(.system(size: 13.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(AppTheme.borderStrong, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            CardContainer {
                SectionLabel(title: "SAVED MOTIONS", trailing: String(format: "%.2fx", store.playbackSpeed))

                HStack(spacing: 10) {
                    Slider(value: $store.playbackSpeed, in: 0.25...2.0, step: 0.25)
                        .tint(.white)
                    Toggle("Loop", isOn: $store.playbackLoop)
                        .labelsHidden()
                        .tint(.white)
                    Text("Loop")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(AppTheme.textSecondary)
                }

                if snapshot.isPlaying {
                    ProgressView(value: snapshot.playProgress)
                        .tint(.white)
                }

                if items.isEmpty {
                    Text("No saved motions yet.")
                        .font(.system(size: 12))
                        .foregroundColor(AppTheme.textSecondary)
                } else {
                    VStack(spacing: 8) {
                        ForEach(items) { rec in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rec.name)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(String(format: "%.1f s · %d samples", rec.durationSec, rec.sampleCount))
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundColor(AppTheme.textSecondary)
                                }

                                Spacer()

                                Button {
                                    if snapshot.isPlaying && snapshot.playingRecordingID == rec.id {
                                        store.stopPlayback()
                                    } else {
                                        store.playRecording(robot, recording: rec)
                                    }
                                } label: {
                                    let isThisPlaying = snapshot.isPlaying && snapshot.playingRecordingID == rec.id
                                    Image(systemName: isThisPlaying ? "stop.fill" : "play.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(isThisPlaying ? .white : .black)
                                        .frame(width: 36, height: 34)
                                        .background(isThisPlaying ? AppTheme.danger : Color.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                .buttonStyle(PressScaleButtonStyle())

                                Button {
                                    store.deleteRecording(robot, recording: rec)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(AppTheme.textSecondary)
                                        .frame(width: 32, height: 34)
                                        .background(AppTheme.surfaceElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                            .padding(10)
                            .background(AppTheme.surfaceElevated.opacity(0.65))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - VLA (Vision-Language-Action)

struct VLASectionView: View {
    let robot: RobotID
    var onStarted: (() -> Void)? = nil
    @EnvironmentObject private var store: RobotStore

    private let presets = [
        "Stack all 3 cubes",
        "Pick red cube",
        "Pick green cube",
        "Pick blue cube",
        "Inspect cube",
        "Wave arms",
    ]

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardContainer {
                SectionLabel(title: "VLA BACKEND", trailing: store.vlaDryRun ? "DRY RUN" : "LIVE")

                Picker("Backend", selection: $store.vlaBackend) {
                    ForEach(VLABackend.allCases) { backend in
                        Text(backend.title).tag(backend)
                    }
                }
                .pickerStyle(.segmented)

                Toggle(isOn: $store.vlaDryRun) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dry Run (Safe)")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Preview actions without moving motors")
                            .font(.system(size: 11))
                            .foregroundColor(AppTheme.textSecondary)
                    }
                }
                .tint(AppTheme.ok)

                VStack(alignment: .leading, spacing: 6) {
                    Text("TASK PROMPT")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                    TextField("e.g. Stack all 3 cubes", text: $store.vlaPrompt)
                        .font(.system(size: 13.5))
                        .foregroundColor(.white)
                        .padding(11)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                // Quick preset chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(presets, id: \.self) { preset in
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                store.vlaPrompt = preset
                            } label: {
                                Text(preset)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(store.vlaPrompt == preset ? .black : .white)
                                    .padding(.horizontal, 10)
                                    .frame(height: 28)
                                    .background(store.vlaPrompt == preset ? Color.white : AppTheme.surfaceElevated)
                                    .overlay(
                                        Capsule().stroke(AppTheme.border, lineWidth: 1)
                                    )
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    let wasRunning = snapshot.isVLARunning
                    store.toggleVLA(robot)
                    if !wasRunning {
                        onStarted?()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: snapshot.isVLARunning ? "stop.fill" : "sparkles")
                            .font(.system(size: 12, weight: .bold))
                        Text(snapshot.isVLARunning ? "Stop VLA" : "Run VLA Policy")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundColor(snapshot.isVLARunning ? .white : .black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(snapshot.isVLARunning ? AppTheme.danger : Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            CardContainer {
                SectionLabel(title: "POLICY STATUS")
                Text(snapshot.vlaStatus)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(snapshot.isVLARunning ? AppTheme.ok : AppTheme.textSecondary)
            }
        }
    }
}

// MARK: - Live Camera

struct CameraSectionView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore
    @State private var refreshToken = UUID()

    var body: some View {
        CardContainer {
            SectionLabel(title: "LIVE CAMERA", trailing: store.demoMode ? "OFFLINE" : "WIFI")

            if let url = store.cameraURL(for: robot) {
                AsyncImage(url: URL(string: "\(url.absoluteString)?t=\(refreshToken.uuidString)")) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    case .failure:
                        cameraPlaceholder(title: "Stream unreachable", subtitle: "Check Mac backend & camera selection")
                    default:
                        ProgressView()
                            .tint(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)
                    }
                }

                Button {
                    refreshToken = UUID()
                } label: {
                    Label("Refresh Snapshot", systemImage: "arrow.clockwise")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                }
                .buttonStyle(PressScaleButtonStyle())
            } else {
                cameraPlaceholder(title: "Camera Preview", subtitle: "Turn off Demo Mode in Settings to stream from your Mac.")
            }
        }
    }

    private func cameraPlaceholder(title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "video.slash")
                .font(.system(size: 26))
                .foregroundColor(AppTheme.textSecondary)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(Color(white: 0.03))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }
}
