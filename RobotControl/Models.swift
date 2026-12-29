import SwiftUI

enum RobotID: String, CaseIterable, Identifiable {
    case fr3Dual = "fr3_dual"
    case myCobot = "mycobot_320"
    case so101 = "so101"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .fr3Dual: return "FR3 Dual-Arm"
        case .myCobot: return "myCobot 320 Pi"
        case .so101: return "SO-101"
        }
    }

    var subtitle: String {
        switch self {
        case .fr3Dual: return "6-DOF Dual Station"
        case .myCobot: return "6-DOF Collaborative Arm"
        case .so101: return "6-DOF Follower / Leader"
        }
    }

    var defaultPort: Int {
        switch self {
        case .fr3Dual, .myCobot: return 8010
        case .so101: return 8000
        }
    }

    var jointLabels: [String] {
        switch self {
        case .fr3Dual: return ["J1", "J2", "J3", "J4", "J5", "J6"]
        case .myCobot: return ["J1", "J2", "J3", "J4", "J5", "J6"]
        case .so101: return ["Pan", "Lift", "Elbow", "Flex", "Roll", "Grip"]
        }
    }

    var symbolName: String {
        switch self {
        case .fr3Dual: return "arrow.left.and.right.square"
        case .myCobot: return "cube.transparent"
        case .so101: return "hand.raised"
        }
    }
}

enum ConnectionStatus: String {
    case demo = "SIM (DEMO)"
    case connected = "ONLINE"
    case disconnected = "OFFLINE"
    case error = "ERROR"

    var color: Color {
        switch self {
        case .demo: return Color(red: 0.90, green: 0.70, blue: 0.22)
        case .connected: return Color(red: 0.24, green: 0.78, blue: 0.45)
        case .disconnected: return Color(white: 0.45)
        case .error: return Color(red: 0.88, green: 0.26, blue: 0.26)
        }
    }
}

struct RobotStateSnapshot {
    var status: ConnectionStatus = .demo
    var modeText: String = "Ready"
    var isConnected: Bool = true
    var isJogging: Bool = false
    var joints: [Double] = [0, -30, 60, -30, 90, 0]
    var homePose: [Double] = [0, -30, 60, -30, 90, 0]
    var rateHz: Double = 60.0
    var lastError: String? = nil
}

enum AppTheme {
    static let background = Color.black
    static let surface = Color(white: 0.06)
    static let surfaceElevated = Color(white: 0.10)
    static let border = Color(white: 0.16)
    static let textPrimary = Color.white
    static let textSecondary = Color(white: 0.56)
    static let accent = Color.white
    static let danger = Color(red: 0.78, green: 0.16, blue: 0.16)
    static let ok = Color(red: 0.24, green: 0.78, blue: 0.45)
    static let warn = Color(red: 0.90, green: 0.70, blue: 0.22)
}
