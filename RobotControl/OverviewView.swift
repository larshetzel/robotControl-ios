import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var store: RobotStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.demoMode {
                        if let foundMac = store.discoveredMacs.first {
                            HStack(spacing: 10) {
                                Image(systemName: "laptopcomputer")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(AppTheme.ok)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(foundMac.name) found")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text("Tap to connect automatically over Wi-Fi")
                                        .font(.system(size: 11))
                                        .foregroundColor(AppTheme.textSecondary)
                                }
                                Spacer()
                                Button("Connect") {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    Task { await store.connect(to: foundMac) }
                                }
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .background(Color.white)
                                .clipShape(Capsule())
                                .buttonStyle(PressScaleButtonStyle())
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.ok.opacity(0.45), lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            HStack(spacing: 10) {
                                Image(systemName: "waveform.path.ecg")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(AppTheme.warn)
                                Text("Offline Sim Mode — open robotControl on your Mac to connect automatically via Wi-Fi.")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(AppTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppTheme.surface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.warn.opacity(0.28), lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }

                    SectionLabel(title: "ROBOT STATIONS", trailing: "\(RobotID.allCases.count) READY")
                        .padding(.top, 2)

                    ForEach(RobotID.allCases) { robot in
                        NavigationLink(value: robot) {
                            RobotCardView(robot: robot, snapshot: store.states[robot] ?? RobotStateSnapshot())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }

                    if let banner = store.lastActionBanner {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(AppTheme.ok)
                                .frame(width: 6, height: 6)
                            Text(banner)
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            Capsule().stroke(AppTheme.borderStrong, lineWidth: 1)
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            .background(AppTheme.background)
            .navigationDestination(for: RobotID.self) { robot in
                RobotDetailView(robot: robot)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct RobotCardView: View {
    let robot: RobotID
    let snapshot: RobotStateSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: robot.symbolName)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.white)
                    .frame(width: 38, height: 38)
                    .background(AppTheme.surfaceElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(robot.name)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(robot.subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(AppTheme.textSecondary)
                }

                Spacer()

                StatusPill(text: snapshot.status.rawValue, color: snapshot.status.color)
            }

            // Mini live joint bars
            HStack(spacing: 4) {
                ForEach(0..<min(6, snapshot.joints.count), id: \.self) { i in
                    let norm = CGFloat(min(1, max(0.06, (snapshot.joints[i] + 180.0) / 360.0)))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(white: 0.14))
                        .frame(height: 5)
                        .overlay(alignment: .leading) {
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.white.opacity(snapshot.isConnected ? 0.85 : 0.3))
                                    .frame(width: geo.size.width * norm, height: 5)
                            }
                        }
                }
            }

            HStack(spacing: 16) {
                MetricCell(label: "MODE", value: snapshot.modeText.uppercased())
                MetricCell(label: "PORT", value: ":\(robot.defaultPort)")
                MetricCell(label: "LOOP", value: String(format: "%.0f Hz", snapshot.rateHz))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(AppTheme.textSecondary)
            }
        }
        .padding(14)
        .background(AppTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct MetricCell: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
        }
    }
}
