import SwiftUI

@main
struct RobotControlApp: App {
    @StateObject private var store = RobotStore()

    var body: some Scene {
        WindowGroup {
            SingleScreenWorkspace()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(.white)
        }
    }
}

private enum DockMode: String, CaseIterable, Identifiable {
    case sim = "Sim"
    case jog = "Jog"
    case tools = "Tools"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .sim: return "point.topleft.down.curvedto.point.bottomright.up"
        case .jog: return "slider.horizontal.3"
        case .tools: return "square.grid.2x2"
        }
    }
}

private struct SingleScreenWorkspace: View {
    @EnvironmentObject private var store: RobotStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedRobot: RobotID = .fr3Dual
    @State private var dockMode: DockMode = .sim
    @State private var showToolsSheet = false
    @State private var showMacSheet = false
    @State private var stopFlash = false
    @Namespace private var dockNS

    private var snapshot: RobotStateSnapshot {
        store.states[selectedRobot] ?? RobotStateSnapshot()
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppTheme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Single ultra-clean top bar (Robot dropdown · Mac status · Compact red STOP circle)
                topBar

                // Hero content (~82% of screen, zero nested bars)
                Group {
                    if dockMode == .sim {
                        FullScreenSimView(robot: selectedRobot)
                    } else {
                        ScrollView {
                            RobotDetailView(robot: selectedRobot)
                                .padding(.bottom, 96)
                        }
                    }
                }
                .id(dockMode)
                .transition(.opacity)
            }

            // Floating Toast Banner (subtle, above dock)
            if let banner = store.lastActionBanner {
                Text(banner)
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)
                    .overlay(Capsule().stroke(AppTheme.borderStrong, lineWidth: 1))
                    .clipShape(Capsule())
                    .padding(.bottom, 82)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Floating Glass Pill Dock (Sim · Jog · Tools)
            floatingDock
                .padding(.bottom, 14)
        }
        .sheet(isPresented: $showToolsSheet) {
            ToolsSheetView(robot: selectedRobot, onDismiss: { showToolsSheet = false })
                .environmentObject(store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color(red: 0.05, green: 0.05, blue: 0.06))
        }
        .sheet(isPresented: $showMacSheet) {
            NavigationStack {
                SettingsView()
                    .environmentObject(store)
                    .navigationTitle("Mac Connection")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showMacSheet = false }
                                .fontWeight(.semibold)
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color.black)
        }
        .onChange(of: selectedRobot) { _, newRobot in
            store.stopJog()
            store.selectRobotOnMac(newRobot)
        }
        .onChange(of: dockMode) { _, _ in store.stopJog() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.startBonjour()
                Task { await store.refreshAll() }
            }
        }
    }

    // MARK: - Single Top Row

    private var topBar: some View {
        HStack(spacing: 8) {
            Text("LARSHETZELLABS")
                .font(.system(size: 12.5, weight: .heavy))
                .tracking(0.55)
                .foregroundColor(.white)
                .lineLimit(1)

            // Robot Selector Dropdown Menu
            Menu {
                ForEach(RobotID.allCases) { robot in
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            selectedRobot = robot
                        }
                    } label: {
                        Label(
                            robot.name,
                            systemImage: selectedRobot == robot ? "checkmark" : robot.symbolName
                        )
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(snapshot.status.color)
                        .frame(width: 6.5, height: 6.5)
                        .shadow(color: snapshot.status.color.opacity(0.7), radius: 3)
                    Text(selectedRobot.shortName)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(.white)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(AppTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(AppTheme.surface)
                .overlay(Capsule().stroke(AppTheme.border, lineWidth: 1))
                .clipShape(Capsule())
            }

            Spacer(minLength: 4)

            // Mac / Bonjour status button (opens clean sheet)
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                showMacSheet = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.demoMode ? "laptopcomputer.slash" : "laptopcomputer")
                        .font(.system(size: 12, weight: .semibold))
                    if !store.demoMode && snapshot.status == .connected {
                        Text("MAC")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                    } else if store.demoMode && !store.discoveredMacs.isEmpty {
                        Circle()
                            .fill(AppTheme.ok)
                            .frame(width: 6, height: 6)
                    }
                }
                .foregroundColor(!store.demoMode && snapshot.status == .connected ? AppTheme.ok : AppTheme.textSecondary)
                .padding(.horizontal, 11)
                .frame(height: 36)
                .background(AppTheme.surface)
                .overlay(
                    Capsule().stroke(
                        (!store.demoMode && snapshot.status == .connected) || (store.demoMode && !store.discoveredMacs.isEmpty)
                        ? AppTheme.ok.opacity(0.45)
                        : AppTheme.border,
                        lineWidth: 1
                    )
                )
                .clipShape(Capsule())
            }
            .buttonStyle(PressScaleButtonStyle())

            // Compact circular red STOP button (zero wasted bottom strip!)
            Button {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                store.stopAll()
                withAnimation(.easeOut(duration: 0.1)) { stopFlash = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    withAnimation(.easeOut(duration: 0.2)) { stopFlash = false }
                }
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(stopFlash ? AppTheme.dangerBright : AppTheme.danger))
                    .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
                    .shadow(color: AppTheme.danger.opacity(0.45), radius: stopFlash ? 10 : 4)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Emergency Stop All")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    // MARK: - Floating Dock

    private var floatingDock: some View {
        HStack(spacing: 4) {
            ForEach(DockMode.allCases) { mode in
                let isActive = (mode == .tools ? showToolsSheet : (!showToolsSheet && dockMode == mode))
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if mode == .tools {
                        showToolsSheet = true
                    } else {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                            dockMode = mode
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(mode.rawValue)
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(isActive ? .black : Color(white: 0.78))
                    .padding(.horizontal, 16)
                    .frame(height: 42)
                    .background {
                        if isActive && mode != .tools {
                            Capsule()
                                .fill(Color.white)
                                .matchedGeometryEffect(id: "floatingDockPill", in: dockNS)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(.ultraThinMaterial)
        .background(Color.black.opacity(0.55))
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.65), radius: 18, y: 8)
    }
}

// MARK: - Full-Screen Hero Sim & IK

private struct FullScreenSimView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                MuJoCoHeroSimView(robot: robot)
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 96)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - Clean Bottom Sheet for Tools (Teleop · Record · VLA · IK · Camera)

private struct ToolsSheetView: View {
    let robot: RobotID
    let onDismiss: () -> Void
    @EnvironmentObject private var store: RobotStore
    @State private var activeTool = 2

    private let titles = ["Teleop", "Record", "VLA", "IK", "Camera"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("TOOLS · \(robot.shortName.uppercased())")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(AppTheme.textSecondary)
                Spacer()
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    store.goHome(robot)
                } label: {
                    Label("Home", systemImage: "house.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 10)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(titles.enumerated()), id: \.offset) { idx, title in
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                activeTool = idx
                            }
                        } label: {
                            Text(title)
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(activeTool == idx ? .black : .white)
                                .padding(.horizontal, 14)
                                .frame(height: 34)
                                .background(activeTool == idx ? Color.white : AppTheme.surfaceElevated)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 10)

            ScrollView {
                VStack(spacing: 12) {
                    switch activeTool {
                    case 0: TeleopSectionView(robot: robot)
                    case 1: RecordReplaySectionView(robot: robot)
                    case 2: VLASectionView(robot: robot, onStarted: onDismiss)
                    case 3: NativeSimIKView(robot: robot)
                    default: CameraSectionView(robot: robot)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
    }
}
