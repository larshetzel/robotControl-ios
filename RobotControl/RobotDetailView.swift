import SwiftUI

struct RobotDetailView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSection: DetailSection = .simIK
    @State private var showTorqueWarning = false

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Navigation header
                HStack(spacing: 10) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(AppTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    VStack(alignment: .leading, spacing: 1) {
                        Text(robot.name)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                        Text(snapshot.modeText)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                    }

                    Spacer()

                    StatusPill(text: snapshot.status.rawValue, color: snapshot.status.color)
                }

                // Live kinematics micro-strip
                HStack(spacing: 8) {
                    KinBadge(label: "TIP X", value: String(format: "%+.0f mm", snapshot.tipXYZ[safe: 0] ?? 0))
                    KinBadge(label: "TIP Y", value: String(format: "%+.0f mm", snapshot.tipXYZ[safe: 1] ?? 0))
                    KinBadge(label: "TIP Z", value: String(format: "%+.0f mm", snapshot.tipXYZ[safe: 2] ?? 0))
                    KinBadge(label: "DEX w", value: String(format: "%.2f", snapshot.dexterity))
                }

                // FR3 Dual-Arm selector
                if robot == .fr3Dual {
                    HStack(spacing: 4) {
                        ForEach(ArmSelection.allCases) { arm in
                            let active = snapshot.selectedArm == arm
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                var s = store.states[robot] ?? RobotStateSnapshot()
                                s.selectedArm = arm
                                store.states[robot] = s
                            } label: {
                                Text(arm.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(active ? .black : AppTheme.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 28)
                                    .background(active ? Color.white : Color.clear)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(AppTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                }

                // Quick actions row
                HStack(spacing: 8) {
                    ActionButton(
                        title: snapshot.isConnected ? "Disconnect" : "Sim Connect",
                        icon: snapshot.isConnected ? "bolt.slash" : "bolt.fill",
                        filled: !snapshot.isConnected
                    ) {
                        store.toggleSimConnection(robot)
                    }

                    ActionButton(title: "Home", icon: "house", filled: false) {
                        store.goHome(robot)
                    }

                    ActionButton(title: "Stop", icon: "stop.circle", filled: false) {
                        store.stopRobot(robot)
                    }
                }

                // Sliding animated section tabs
                SlidingSectionBar(selection: $selectedSection)

                // Active section content with clean transition
                Group {
                    switch selectedSection {
                    case .simIK:
                        NativeSimIKView(robot: robot)
                    case .jog:
                        jogSection
                    case .teleop:
                        TeleopSectionView(robot: robot)
                    case .record:
                        RecordReplaySectionView(robot: robot)
                    case .vla:
                        VLASectionView(robot: robot)
                    case .camera:
                        CameraSectionView(robot: robot)
                    case .mac3D:
                        VStack(spacing: 12) {
                            MacWebSimView(robot: robot, path: "/show")
                            MacWebSimView(robot: robot, path: "/kinematics")
                        }
                    }
                }
                .id(selectedSection)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 6)),
                    removal: .opacity
                ))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(AppTheme.background)
        .toolbar(.hidden, for: .navigationBar)
        .alert("Release holding torque?", isPresented: $showTorqueWarning) {
            Button("Cancel", role: .cancel) {}
            Button("Release Torque", role: .destructive) {
                store.toggleHandGuiding(robot)
            }
        } message: {
            Text("Support the arm physically before disabling holding torque. It may move under its own weight.")
        }
        .onChange(of: selectedSection) { _, _ in
            store.stopJog()
        }
        .onDisappear {
            store.stopJog()
        }
    }

    private var jogSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardContainer {
                SectionLabel(title: "JOG SPEED", trailing: String(format: "%.0f °/s", store.jogSpeedDegPerSec))
                Slider(value: $store.jogSpeedDegPerSec, in: 1...30, step: 1)
                    .tint(.white)

                HStack(spacing: 8) {
                    Button {
                        if snapshot.isHandGuiding {
                            store.toggleHandGuiding(robot)
                        } else {
                            showTorqueWarning = true
                        }
                    } label: {
                        Label(
                            snapshot.isHandGuiding ? "Hold Pose" : "Drag-Teach",
                            systemImage: snapshot.isHandGuiding ? "lock.fill" : "hand.raised"
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(snapshot.isHandGuiding ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(snapshot.isHandGuiding ? AppTheme.warn : AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        store.teachHome(robot)
                    } label: {
                        Label("Teach Home", systemImage: "pin")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(AppTheme.surfaceElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Button {
                        store.resetErrors(robot)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 36)
                            .background(AppTheme.surfaceElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            CardContainer {
                SectionLabel(title: "JOINTS (HOLD TO JOG)")

                ForEach(Array(robot.jointLabels.enumerated()), id: \.offset) { index, label in
                    JointRow(
                        label: label,
                        angle: index < snapshot.joints.count ? snapshot.joints[index] : 0,
                        onPressStart: { dir in
                            store.startJog(robot: robot, jointIndex: index, direction: dir)
                        },
                        onPressEnd: {
                            store.stopJog()
                        }
                    )
                }
            }
        }
    }
}

private struct KinBadge: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)
            Text(value)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(AppTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }
}

private struct ActionButton: View {
    let title: String
    let icon: String
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(filled ? .black : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(filled ? Color.white : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(filled ? Color.white : AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

private struct JointRow: View {
    let label: String
    let angle: Double
    let onPressStart: (Double) -> Void
    let onPressEnd: () -> Void

    @State private var holdingNeg = false
    @State private var holdingPos = false

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .frame(width: 46, alignment: .leading)

            GeometryReader { geo in
                let norm = CGFloat(min(1, max(0, (angle + 180.0) / 360.0)))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(white: 0.14))
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white)
                        .frame(width: max(4, geo.size.width * norm), height: 6)
                }
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: 16)

            Text(String(format: "%+6.1f°", angle))
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundColor(.white)
                .frame(width: 62, alignment: .trailing)

            HoldJogButton(symbol: "minus", isActive: $holdingNeg) {
                onPressStart(-1)
            } onEnd: {
                onPressEnd()
            }

            HoldJogButton(symbol: "plus", isActive: $holdingPos) {
                onPressStart(1)
            } onEnd: {
                onPressEnd()
            }
        }
        .padding(.vertical, 3)
    }
}

private struct HoldJogButton: View {
    let symbol: String
    @Binding var isActive: Bool
    let onStart: () -> Void
    let onEnd: () -> Void

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(isActive ? .black : .white)
            .frame(width: 38, height: 34)
            .background(isActive ? Color.white : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isActive ? Color.white : AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .scaleEffect(isActive ? 0.93 : 1.0)
            .animation(.easeOut(duration: 0.1), value: isActive)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isActive {
                            isActive = true
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            onStart()
                        }
                    }
                    .onEnded { _ in
                        isActive = false
                        onEnd()
                    }
            )
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
