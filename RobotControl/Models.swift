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

    var shortName: String {
        switch self {
        case .fr3Dual: return "FR3"
        case .myCobot: return "myCobot"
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
        case .fr3Dual, .myCobot: return ["J1", "J2", "J3", "J4", "J5", "J6"]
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

    var teleopSources: [TeleopSource] {
        switch self {
        case .fr3Dual: return [.mirror, .quest, .hand]
        case .myCobot: return [.quest, .hand]
        case .so101: return [.leader, .quest, .hand]
        }
    }
}

enum ArmSelection: String, CaseIterable, Identifiable {
    case left = "fr3_left"
    case right = "fr3_right"
    case both = "both"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .left: return "Left"
        case .right: return "Right"
        case .both: return "Both"
        }
    }
}

enum TeleopSource: String, CaseIterable, Identifiable {
    case leader = "leader"
    case mirror = "mirror"
    case quest = "quest"
    case hand = "hand"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .leader: return "Leader Arm"
        case .mirror: return "Dual-Arm Mirror"
        case .quest: return "Meta Quest WebXR"
        case .hand: return "Webcam Hand"
        }
    }

    var icon: String {
        switch self {
        case .leader: return "arrow.triangle.2.circlepath"
        case .mirror: return "arrow.left.and.right"
        case .quest: return "visionpro"
        case .hand: return "hand.point.up.left"
        }
    }
}

enum VLABackend: String, CaseIterable, Identifiable {
    case roboticsPlugin = "robotics_plugin"
    case geminiRobotics = "gemini_robotics"
    case lerobot = "lerobot"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .roboticsPlugin: return "Antigravity MuJoCo"
        case .geminiRobotics: return "Gemini 4 VLM"
        case .lerobot: return "LeRobot Policy"
        }
    }
}

enum DetailSection: String, CaseIterable, Identifiable {
    case simIK = "Sim & IK"
    case jog = "Jog"
    case teleop = "Teleop"
    case record = "Record"
    case vla = "VLA"
    case camera = "Camera"
    case mac3D = "Mac 3D"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .simIK: return "point.topleft.down.curvedto.point.bottomright.up"
        case .jog: return "slider.horizontal.3"
        case .teleop: return "gamecontroller"
        case .record: return "record.circle"
        case .vla: return "sparkles"
        case .camera: return "video"
        case .mac3D: return "cube"
        }
    }
}

struct SavedRecording: Identifiable, Hashable {
    let id: String
    var name: String
    var durationSec: Double
    var sampleCount: Int
    var frames: [[Double]]
}

enum ConnectionStatus: String {
    case demo = "DEMO"
    case connected = "ONLINE"
    case disconnected = "OFFLINE"
    case error = "ERROR"

    var color: Color {
        switch self {
        case .demo: return AppTheme.warn
        case .connected: return AppTheme.ok
        case .disconnected: return Color(white: 0.45)
        case .error: return AppTheme.dangerBright
        }
    }
}

struct RobotStateSnapshot {
    var status: ConnectionStatus = .demo
    var modeText: String = "Ready"
    var isConnected: Bool = true
    var isJogging: Bool = false
    var isHandGuiding: Bool = false
    var isTeleopRunning: Bool = false
    var isRecording: Bool = false
    var isPlaying: Bool = false
    var playingRecordingID: String? = nil
    var playProgress: Double = 0
    var isVLARunning: Bool = false
    var vlaStatus: String = "Idle"
    var selectedArm: ArmSelection = .left
    var joints: [Double] = [0, -30, 60, -30, 90, 0]
    var homePose: [Double] = [0, -30, 60, -30, 90, 0]
    var tipXYZ: [Double] = [210, 0, 185]
    var dexterity: Double = 0.72
    var rateHz: Double = 60.0
    var lastError: String? = nil
}

enum AppTheme {
    static let background = Color.black
    static let surface = Color(red: 0.055, green: 0.055, blue: 0.06)
    static let surfaceElevated = Color(red: 0.10, green: 0.10, blue: 0.11)
    static let border = Color(white: 0.16)
    static let borderStrong = Color(white: 0.28)
    static let textPrimary = Color.white
    static let textSecondary = Color(white: 0.56)
    static let danger = Color(red: 0.76, green: 0.15, blue: 0.15)
    static let dangerBright = Color(red: 0.94, green: 0.28, blue: 0.28)
    static let ok = Color(red: 0.24, green: 0.78, blue: 0.45)
    static let warn = Color(red: 0.92, green: 0.72, blue: 0.22)
}
