import SwiftUI

@main
struct RobotControlApp: App {
    @StateObject private var store = RobotStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(.white)
        }
    }
}

private struct RootTabView: View {
    @EnvironmentObject private var store: RobotStore
    @State private var selectedTab = 0

    var body: some View {
        VStack(spacing: 0) {
            BrandHeader(
                statusText: store.overallStatusText,
                statusColor: store.overallStatusColor
            )

            TabView(selection: $selectedTab) {
                OverviewView()
                    .tag(0)
                    .tabItem {
                        Label("Overview", systemImage: "square.grid.2x2")
                    }

                SettingsView()
                    .tag(1)
                    .tabItem {
                        Label("Settings", systemImage: "gearshape")
                    }
            }
            .tint(.white)

            StopAllBar {
                store.stopAll()
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
    }
}
