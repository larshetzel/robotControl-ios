import SwiftUI
import SceneKit

/// Hero MuJoCo 3D Sim view:
/// - When connected to Mac over Wi-Fi: streams the live Mac MuJoCo WebGL view (`/show`) with a toggle for local 3D.
/// - When offline / Demo Mode: renders a real interactive 3D SceneKit articulated robot simulation
///   (360° touch orbit, pinch-to-zoom, MuJoCo-style grid floor, live 6-DOF joint animation).
struct MuJoCoHeroSimView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore
    @State private var preferMacWebGL = true

    private var snapshot: RobotStateSnapshot {
        store.states[robot] ?? RobotStateSnapshot()
    }

    private var isMacConnected: Bool {
        !store.demoMode && snapshot.status == .connected
    }

    var body: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                if isMacConnected && preferMacWebGL {
                    MacWebSimView(robot: robot, path: "/show")
                        .id("mac-\(robot.rawValue)")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SceneKitRobotView(
                        robot: robot,
                        jointsDeg: snapshot.joints,
                        isPlayingOrMoving: snapshot.isJogging || snapshot.isPlaying || snapshot.isVLARunning
                    )
                    .id("local3d-\(robot.rawValue)")
                }

                // Minimal floating HUD overlay
                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(isMacConnected ? AppTheme.ok : AppTheme.warn)
                            .frame(width: 6, height: 6)
                        Text(isMacConnected && preferMacWebGL ? "MUJOCO LIVE" : "MUJOCO 3D SIM")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())

                    Spacer()

                    if isMacConnected {
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            preferMacWebGL.toggle()
                        } label: {
                            Text(preferMacWebGL ? "Local 3D" : "Mac Live")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)

                // Bottom-left subtle interaction hint + quick Home button
                VStack {
                    Spacer()
                    if snapshot.isVLARunning {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(AppTheme.ok)
                            Text(snapshot.vlaStatus)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial)
                        .overlay(Capsule().stroke(AppTheme.ok.opacity(0.45), lineWidth: 1))
                        .clipShape(Capsule())
                        .padding(.horizontal, 12)
                    }
                    HStack {
                        Text("Drag: orbit · Pinch: zoom")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(Color(white: 0.6))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())

                        Spacer()

                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            store.goHome(robot)
                        } label: {
                            Label("Home", systemImage: "house.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 11)
                                .frame(height: 30)
                                .background(Color.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                    .padding(12)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 460)
            .background(Color(red: 0.03, green: 0.03, blue: 0.04))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Compact live joint readout strip
            HStack(spacing: 6) {
                ForEach(0..<min(6, robot.jointLabels.count), id: \.self) { i in
                    VStack(spacing: 2) {
                        Text(robot.jointLabels[i])
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                        Text(String(format: "%.0f°", i < snapshot.joints.count ? snapshot.joints[i] : 0))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(AppTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                }
            }
        }
    }
}

// MARK: - Interactive 3D SceneKit Articulated Robot Simulator

private struct SceneKitRobotView: UIViewRepresentable {
    let robot: RobotID
    let jointsDeg: [Double]
    let isPlayingOrMoving: Bool

    final class Coordinator {
        var currentRobot: RobotID?
        var armRigLeft: ArmRig?
        var armRigRight: ArmRig?
    }

    struct ArmRig {
        let root: SCNNode
        let j1Yaw: SCNNode
        let j2Shoulder: SCNNode
        let j3Elbow: SCNNode
        let j4WristPitch: SCNNode
        let j5WristRoll: SCNNode
        let jawLeft: SCNNode
        let jawRight: SCNNode
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = UIColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 1.0)
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = false

        let scene = SCNScene()
        scene.background.contents = UIColor(red: 0.03, green: 0.03, blue: 0.04, alpha: 1.0)
        setupEnvironment(in: scene)
        view.scene = scene

        rebuildRobots(in: scene, coordinator: context.coordinator, robot: robot)
        applyJoints(jointsDeg, coordinator: context.coordinator, animated: false)
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        guard let scene = uiView.scene else { return }
        if context.coordinator.currentRobot != robot {
            rebuildRobots(in: scene, coordinator: context.coordinator, robot: robot)
        }
        applyJoints(jointsDeg, coordinator: context.coordinator, animated: true)
    }

    private func setupEnvironment(in scene: SCNScene) {
        // Camera framed specifically per robot
        let camNode = SCNNode()
        camNode.name = "mainCamera"
        camNode.camera = SCNCamera()
        camNode.camera?.fieldOfView = 42
        camNode.camera?.zNear = 0.05
        camNode.camera?.zFar = 30
        switch robot {
        case .fr3Dual:
            camNode.position = SCNVector3(0.0, 0.72, 1.42)
            camNode.look(at: SCNVector3(0, 0.28, 0))
        case .myCobot:
            camNode.position = SCNVector3(0.28, 0.56, 0.98)
            camNode.look(at: SCNVector3(0, 0.24, 0))
        case .so101:
            camNode.position = SCNVector3(-0.24, 0.48, 0.86)
            camNode.look(at: SCNVector3(0, 0.20, 0))
        }
        scene.rootNode.addChildNode(camNode)

        // Key light
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.intensity = 950
        keyLight.light?.castsShadow = true
        keyLight.light?.shadowColor = UIColor.black.withAlphaComponent(0.55)
        keyLight.position = SCNVector3(1.5, 2.4, 1.8)
        keyLight.look(at: SCNVector3(0, 0.2, 0))
        scene.rootNode.addChildNode(keyLight)

        // Rim / fill light
        let fillLight = SCNNode()
        fillLight.light = SCNLight()
        fillLight.light?.type = .omni
        fillLight.light?.intensity = 420
        fillLight.light?.color = UIColor(red: 0.78, green: 0.88, blue: 1.0, alpha: 1.0)
        fillLight.position = SCNVector3(-1.4, 1.2, -1.2)
        scene.rootNode.addChildNode(fillLight)

        // Ambient light
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 280
        ambient.light?.color = UIColor(white: 0.85, alpha: 1.0)
        scene.rootNode.addChildNode(ambient)

        // MuJoCo-style checkerboard grid floor
        let floor = SCNFloor()
        floor.reflectivity = 0.06
        let floorMat = SCNMaterial()
        floorMat.diffuse.contents = makeGridTexture()
        floorMat.diffuse.wrapS = .repeat
        floorMat.diffuse.wrapT = .repeat
        floorMat.diffuse.contentsTransform = SCNMatrix4MakeScale(18, 18, 1)
        floorMat.roughness.contents = 0.85
        floor.materials = [floorMat]
        let floorNode = SCNNode(geometry: floor)
        scene.rootNode.addChildNode(floorNode)

        // Table workpiece cubes (RGB MuJoCo demo blocks)
        let cubeSpecs: [(Float, Float, UIColor)] = [
            (-0.10, 0.24, UIColor(red: 0.85, green: 0.24, blue: 0.22, alpha: 1.0)),
            ( 0.00, 0.27, UIColor(red: 0.22, green: 0.76, blue: 0.44, alpha: 1.0)),
            ( 0.10, 0.24, UIColor(red: 0.24, green: 0.52, blue: 0.88, alpha: 1.0)),
        ]
        for (x, z, color) in cubeSpecs {
            let box = SCNBox(width: 0.042, height: 0.042, length: 0.042, chamferRadius: 0.004)
            let m = SCNMaterial()
            m.diffuse.contents = color
            m.roughness.contents = 0.35
            box.materials = [m]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(x, 0.021, z)
            scene.rootNode.addChildNode(n)
        }
    }

    private func rebuildRobots(in scene: SCNScene, coordinator: Coordinator, robot: RobotID) {
        coordinator.armRigLeft?.root.removeFromParentNode()
        coordinator.armRigRight?.root.removeFromParentNode()
        coordinator.armRigLeft = nil
        coordinator.armRigRight = nil
        coordinator.currentRobot = robot

        switch robot {
        case .fr3Dual:
            let left = buildArm(
                bodyColor: UIColor(white: 0.88, alpha: 1.0),
                jointColor: UIColor(white: 0.16, alpha: 1.0),
                accentColor: UIColor(red: 0.48, green: 0.64, blue: 0.83, alpha: 1.0),
                scale: 1.0
            )
            left.root.position = SCNVector3(-0.28, 0, -0.05)
            scene.rootNode.addChildNode(left.root)
            coordinator.armRigLeft = left

            let right = buildArm(
                bodyColor: UIColor(white: 0.88, alpha: 1.0),
                jointColor: UIColor(white: 0.16, alpha: 1.0),
                accentColor: UIColor(red: 0.36, green: 0.66, blue: 0.60, alpha: 1.0),
                scale: 1.0
            )
            right.root.position = SCNVector3(0.28, 0, -0.05)
            scene.rootNode.addChildNode(right.root)
            coordinator.armRigRight = right

        case .myCobot:
            let arm = buildArm(
                bodyColor: UIColor(white: 0.94, alpha: 1.0),
                jointColor: UIColor(white: 0.12, alpha: 1.0),
                accentColor: UIColor(red: 0.24, green: 0.78, blue: 0.45, alpha: 1.0),
                scale: 0.88
            )
            arm.root.position = SCNVector3(0, 0, -0.04)
            scene.rootNode.addChildNode(arm.root)
            coordinator.armRigLeft = arm

        case .so101:
            let arm = buildArm(
                bodyColor: UIColor(white: 0.20, alpha: 1.0),
                jointColor: UIColor(white: 0.08, alpha: 1.0),
                accentColor: UIColor(red: 0.92, green: 0.72, blue: 0.22, alpha: 1.0),
                scale: 0.78
            )
            arm.root.position = SCNVector3(0, 0, -0.02)
            scene.rootNode.addChildNode(arm.root)
            coordinator.armRigLeft = arm
        }
    }

    private func buildArm(bodyColor: UIColor, jointColor: UIColor, accentColor: UIColor, scale: Float) -> ArmRig {
        let root = SCNNode()
        root.scale = SCNVector3(scale, scale, scale)

        let bodyMat = SCNMaterial()
        bodyMat.diffuse.contents = bodyColor
        bodyMat.metalness.contents = 0.25
        bodyMat.roughness.contents = 0.35

        let jointMat = SCNMaterial()
        jointMat.diffuse.contents = jointColor
        jointMat.metalness.contents = 0.4
        jointMat.roughness.contents = 0.45

        let accentMat = SCNMaterial()
        accentMat.diffuse.contents = accentColor
        accentMat.emission.contents = accentColor.withAlphaComponent(0.25)

        // Base pedestal
        let baseCyl = SCNCylinder(radius: 0.072, height: 0.08)
        baseCyl.materials = [jointMat]
        let baseNode = SCNNode(geometry: baseCyl)
        baseNode.position = SCNVector3(0, 0.04, 0)
        root.addChildNode(baseNode)

        // Accent LED ring
        let ring = SCNTorus(ringRadius: 0.072, pipeRadius: 0.005)
        ring.materials = [accentMat]
        let ringNode = SCNNode(geometry: ring)
        ringNode.position = SCNVector3(0, 0.078, 0)
        root.addChildNode(ringNode)

        // J1 Yaw
        let j1 = SCNNode()
        j1.position = SCNVector3(0, 0.08, 0)
        root.addChildNode(j1)

        let turret = SCNCylinder(radius: 0.056, height: 0.09)
        turret.materials = [bodyMat]
        let turretNode = SCNNode(geometry: turret)
        turretNode.position = SCNVector3(0, 0.045, 0)
        j1.addChildNode(turretNode)

        // J2 Shoulder Pitch
        let j2 = SCNNode()
        j2.position = SCNVector3(0, 0.09, 0)
        j1.addChildNode(j2)

        let shoulderCap = SCNCylinder(radius: 0.048, height: 0.095)
        shoulderCap.materials = [jointMat]
        let shoulderCapNode = SCNNode(geometry: shoulderCap)
        shoulderCapNode.eulerAngles.z = .pi / 2
        j2.addChildNode(shoulderCapNode)

        let upperArm = SCNCapsule(capRadius: 0.036, height: 0.27)
        upperArm.materials = [bodyMat]
        let upperArmNode = SCNNode(geometry: upperArm)
        upperArmNode.position = SCNVector3(0, 0.135, 0)
        j2.addChildNode(upperArmNode)

        // J3 Elbow Pitch
        let j3 = SCNNode()
        j3.position = SCNVector3(0, 0.27, 0)
        j2.addChildNode(j3)

        let elbowCap = SCNCylinder(radius: 0.040, height: 0.082)
        elbowCap.materials = [jointMat]
        let elbowCapNode = SCNNode(geometry: elbowCap)
        elbowCapNode.eulerAngles.z = .pi / 2
        j3.addChildNode(elbowCapNode)

        let foreArm = SCNCapsule(capRadius: 0.029, height: 0.23)
        foreArm.materials = [bodyMat]
        let foreArmNode = SCNNode(geometry: foreArm)
        foreArmNode.position = SCNVector3(0, 0.115, 0)
        j3.addChildNode(foreArmNode)

        // J4 Wrist Pitch
        let j4 = SCNNode()
        j4.position = SCNVector3(0, 0.23, 0)
        j3.addChildNode(j4)

        let wristHub = SCNSphere(radius: 0.032)
        wristHub.materials = [jointMat]
        j4.addChildNode(SCNNode(geometry: wristHub))

        // J5 Wrist Roll + Gripper
        let j5 = SCNNode()
        j5.position = SCNVector3(0, 0.055, 0)
        j4.addChildNode(j5)

        let palm = SCNBox(width: 0.068, height: 0.024, length: 0.032, chamferRadius: 0.004)
        palm.materials = [jointMat]
        j5.addChildNode(SCNNode(geometry: palm))

        let fingerGeo = SCNBox(width: 0.011, height: 0.062, length: 0.018, chamferRadius: 0.002)
        fingerGeo.materials = [accentMat]

        let jawL = SCNNode(geometry: fingerGeo)
        jawL.position = SCNVector3(-0.024, 0.040, 0)
        j5.addChildNode(jawL)

        let jawR = SCNNode(geometry: fingerGeo)
        jawR.position = SCNVector3(0.024, 0.040, 0)
        j5.addChildNode(jawR)

        return ArmRig(
            root: root,
            j1Yaw: j1,
            j2Shoulder: j2,
            j3Elbow: j3,
            j4WristPitch: j4,
            j5WristRoll: j5,
            jawLeft: jawL,
            jawRight: jawR
        )
    }

    private func applyJoints(_ deg: [Double], coordinator: Coordinator, animated: Bool) {
        let rad = deg.map { Float($0 * .pi / 180.0) }
        let q0 = rad.count > 0 ? rad[0] : 0
        let q1 = rad.count > 1 ? rad[1] : -0.45
        let q2 = rad.count > 2 ? rad[2] : 1.05
        let q3 = rad.count > 3 ? rad[3] : -0.6
        let q4 = rad.count > 4 ? rad[4] : 0
        let gripNorm = Float(min(1, max(0, ((deg.count > 5 ? deg[5] : 20) + 90) / 180.0)))
        let jawOffset: Float = 0.009 + gripNorm * 0.022

        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.08 : 0.0
        if let left = coordinator.armRigLeft {
            left.j1Yaw.eulerAngles.y = q0
            left.j2Shoulder.eulerAngles.x = -q1
            left.j3Elbow.eulerAngles.x = q2
            left.j4WristPitch.eulerAngles.x = q3
            left.j5WristRoll.eulerAngles.y = q4
            left.jawLeft.position.x = -jawOffset
            left.jawRight.position.x = jawOffset
        }
        if let right = coordinator.armRigRight {
            // Mirror gently for dual-arm station
            right.j1Yaw.eulerAngles.y = -q0
            right.j2Shoulder.eulerAngles.x = -q1
            right.j3Elbow.eulerAngles.x = q2
            right.j4WristPitch.eulerAngles.x = q3
            right.j5WristRoll.eulerAngles.y = -q4
            right.jawLeft.position.x = -jawOffset
            right.jawRight.position.x = jawOffset
        }
        SCNTransaction.commit()
    }

    private func makeGridTexture() -> UIImage {
        let sz = CGSize(width: 128, height: 128)
        let renderer = UIGraphicsImageRenderer(size: sz)
        return renderer.image { ctx in
            UIColor(red: 0.055, green: 0.058, blue: 0.065, alpha: 1.0).setFill()
            ctx.fill(CGRect(origin: .zero, size: sz))
            UIColor(red: 0.08, green: 0.084, blue: 0.095, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            ctx.fill(CGRect(x: 64, y: 64, width: 64, height: 64))
            UIColor(white: 1.0, alpha: 0.05).setStroke()
            ctx.stroke(CGRect(origin: .zero, size: sz))
        }
    }
}
