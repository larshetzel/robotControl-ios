import SwiftUI

struct RobotDetailView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSection: DetailSection = .simIK

    private enum DetailSection: String, CaseIterable, Identifiable {
        case simIK = "Sim & IK"
        case jog = "Jog"
        case mac3D = "Mac 3D"
        var id: String { rawValue }
    }

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack(spacing: 10) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(AppTheme.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(AppTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(robot.name)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(AppTheme.textPrimary)
                        Text(snapshot.modeText)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                    }

                    Spacer()

                    StatusPill(text: snapshot.status.rawValue, color: snapshot.status.color)
                }

                // Segmented mode switcher
                HStack(spacing: 4) {
                    ForEach(DetailSection.allCases) { sec in
                        Button {
                            selectedSection = sec
                        } label: {
                            Text(sec.rawValue)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(selectedSection == sec ? .black : AppTheme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .background(selectedSection == sec ? Color.white : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(AppTheme.border, lineWidth: 1)
                )

                // Quick actions
                HStack(spacing: 8) {
                    ActionButton(
                        title: snapshot.isConnected ? "Disconnect" : "Connect (Sim)",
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

                switch selectedSection {
                case .simIK:
                    NativeSimIKView(robot: robot)
                case .jog:
                    jogSection
                case .mac3D:
                    MacWebSimView(robot: robot, path: "/show")
                    MacWebSimView(robot: robot, path: "/kinematics")
                }
            }
            .padding(16)
        }
        .background(AppTheme.background)
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            store.stopJog()
        }
    }

    private var jogSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Speed slider
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("JOG SPEED")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                    Spacer()
                    Text(String(format: "%.0f °/s", store.jogSpeedDegPerSec))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppTheme.textPrimary)
                }
                Slider(value: $store.jogSpeedDegPerSec, in: 1...30, step: 1)
                    .tint(.white)
            }
            .padding(12)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // Joint jog controls
            VStack(alignment: .leading, spacing: 10) {
                Text("JOINTS (HOLD TO JOG)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)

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
            .padding(12)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
        }
    }
}

private struct ActionButton: View {
    let title: String
    let icon: String
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(filled ? .black : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(filled ? Color.white : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(filled ? Color.white : AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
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
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Text(label)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(AppTheme.textPrimary)
                    .frame(width: 48, alignment: .leading)

                GeometryReader { geo in
                    let norm = CGFloat(min(1, max(0, (angle + 180.0) / 360.0)))
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(white: 0.14))
                            .frame(height: 6)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white)
                            .frame(width: max(4, geo.size.width * norm), height: 6)
                    }
                    .frame(maxHeight: .infinity, alignment: .center)
                }
                .frame(height: 16)

                Text(String(format: "%+6.1f°", angle))
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(AppTheme.textPrimary)
                    .frame(width: 64, alignment: .trailing)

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
            .frame(width: 36, height: 32)
            .background(isActive ? Color.white : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isActive ? Color.white : AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4))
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
