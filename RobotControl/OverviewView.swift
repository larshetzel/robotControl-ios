import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var store: RobotStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.demoMode {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle")
                                .font(.system(size: 12))
                                .foregroundColor(AppTheme.warn)
                            Text("Demo Mode is active. Switch to Settings to connect to your Mac over Wi-Fi.")
                                .font(.system(size: 11.5))
                                .foregroundColor(AppTheme.textSecondary)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                    }

                    Text("STATIONS")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundColor(AppTheme.textSecondary)
                        .padding(.top, 2)

                    ForEach(RobotID.allCases) { robot in
                        NavigationLink(value: robot) {
                            RobotCardView(robot: robot, snapshot: store.states[robot] ?? RobotStateSnapshot())
                        }
                        .buttonStyle(.plain)
                    }

                    if let banner = store.lastActionBanner {
                        Text(banner)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(AppTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(AppTheme.surfaceElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                    }
                }
                .padding(16)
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
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    Image(systemName: robot.symbolName)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(AppTheme.textPrimary)
                        .frame(width: 32, height: 32)
                        .background(AppTheme.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(robot.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppTheme.textPrimary)
                        Text(robot.subtitle)
                            .font(.system(size: 11.5))
                            .foregroundColor(AppTheme.textSecondary)
                    }
                }

                Spacer()

                StatusPill(text: snapshot.status.rawValue, color: snapshot.status.color)
            }

            HStack(spacing: 14) {
                MetricCell(label: "MODE", value: snapshot.modeText.uppercased())
                MetricCell(label: "PORT", value: ":\(robot.defaultPort)")
                MetricCell(label: "LOOP", value: String(format: "%.0f Hz", snapshot.rateHz))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AppTheme.textSecondary)
            }
        }
        .padding(14)
        .background(AppTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }
}

private struct MetricCell: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(AppTheme.textPrimary)
        }
    }
}
