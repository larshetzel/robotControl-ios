import SwiftUI

/// Clean full-screen Touch Jogger (zero nested pickers — Teleop & Record live cleanly in the Tools sheet).
struct RobotDetailView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore
    @State private var showTorqueWarning = false

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    var body: some View {
        jogSection
            .padding(.horizontal, 14)
            .padding(.top, 4)
            .background(AppTheme.background)
            .alert("Release holding torque?", isPresented: $showTorqueWarning) {
                Button("Cancel", role: .cancel) {}
                Button("Release Torque", role: .destructive) {
                    store.toggleHandGuiding(robot)
                }
            } message: {
                Text("Support the arm physically before disabling holding torque. It may move under its own weight.")
            }
            .onDisappear {
                store.stopJog()
            }
    }

    private var jogSection: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(active ? .black : AppTheme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(active ? Color.white : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
            }

            // Big 44pt+ Joint Jog controls
            CardContainer {
                SectionLabel(title: "HOLD TO JOG", trailing: String(format: "%.0f °/s", store.jogSpeedDegPerSec))
                Slider(value: $store.jogSpeedDegPerSec, in: 1...30, step: 1)
                    .tint(.white)

                ForEach(Array(robot.jointLabels.enumerated()), id: \.offset) { index, label in
                    TouchJointRow(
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

            // Quick utility row (Drag-Teach, Teach Home, Reset)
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
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(snapshot.isHandGuiding ? .black : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(snapshot.isHandGuiding ? AppTheme.warn : AppTheme.surfaceElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    store.teachHome(robot)
                } label: {
                    Label("Teach Home", systemImage: "pin.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    store.resetErrors(robot)
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 48, height: 44)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }
}

private struct TouchJointRow: View {
    let label: String
    let angle: Double
    let onPressStart: (Double) -> Void
    let onPressEnd: () -> Void

    @State private var holdingNeg = false
    @State private var holdingPos = false

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(label)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    Spacer()
                    Text(String(format: "%+6.1f°", angle))
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(AppTheme.textSecondary)
                }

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
                }
                .frame(height: 6)
            }

            BigHoldButton(symbol: "minus", isActive: $holdingNeg) {
                onPressStart(-1)
            } onEnd: {
                onPressEnd()
            }

            BigHoldButton(symbol: "plus", isActive: $holdingPos) {
                onPressStart(1)
            } onEnd: {
                onPressEnd()
            }
        }
        .padding(.vertical, 4)
    }
}

private struct BigHoldButton: View {
    let symbol: String
    @Binding var isActive: Bool
    let onStart: () -> Void
    let onEnd: () -> Void

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .bold))
            .foregroundColor(isActive ? .black : .white)
            .frame(width: 50, height: 44)
            .background(isActive ? Color.white : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isActive ? Color.white : AppTheme.borderStrong, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .scaleEffect(isActive ? 0.92 : 1.0)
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
