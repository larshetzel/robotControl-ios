import SwiftUI
import WebKit

/// Interactive native SwiftUI arm simulator with real-time inverse kinematics.
/// Works 100% offline in Demo Mode, and can also switch to the live Mac WebGL view when online.
struct NativeSimIKView: View {
    let robot: RobotID
    @EnvironmentObject private var store: RobotStore

    // Normalized planar target relative to base (in mm)
    @State private var targetX: Double = 160
    @State private var targetY: Double = 120
    @State private var isDragging = false
    @State private var wristPitchDeg: Double = 0

    // Link lengths (mm) tuned per robot silhouette
    private var l1: Double {
        switch robot {
        case .fr3Dual: return 145
        case .myCobot: return 125
        case .so101: return 110
        }
    }

    private var l2: Double {
        switch robot {
        case .fr3Dual: return 130
        case .myCobot: return 110
        case .so101: return 100
        }
    }

    private var maxReach: Double { l1 + l2 - 2 }
    private var minReach: Double { abs(l1 - l2) + 8 }

    private struct IKResult {
        var theta1: Double // rad
        var theta2: Double // rad
        var elbowX: Double
        var elbowY: Double
        var tipX: Double
        var tipY: Double
        var clamped: Bool
        var dist: Double
    }

    private func solveIK(tx: Double, ty: Double) -> IKResult {
        let rawDist = hypot(tx, ty)
        let dist = min(max(rawDist, minReach), maxReach)
        let clamped = abs(rawDist - dist) > 0.5
        let scale = rawDist > 0.001 ? dist / rawDist : 1.0
        let cx = tx * scale
        let cy = ty * scale

        let cosQ2 = min(1.0, max(-1.0, (dist * dist - l1 * l1 - l2 * l2) / (2 * l1 * l2)))
        let q2 = -acos(cosQ2) // elbow-up configuration
        let k1 = l1 + l2 * cos(q2)
        let k2 = l2 * sin(q2)
        let q1 = atan2(cy, cx) - atan2(k2, k1)

        let ex = l1 * cos(q1)
        let ey = l1 * sin(q1)
        let fx = ex + l2 * cos(q1 + q2)
        let fy = ey + l2 * sin(q1 + q2)

        return IKResult(
            theta1: q1,
            theta2: q2,
            elbowX: ex,
            elbowY: ey,
            tipX: fx,
            tipY: fy,
            clamped: clamped,
            dist: rawDist
        )
    }

    var body: some View {
        let ik = solveIK(tx: targetX, ty: targetY)
        let q1Deg = ik.theta1 * 180 / .pi
        let q2Deg = ik.theta2 * 180 / .pi
        let q3Deg = wristPitchDeg - (q1Deg + q2Deg)

        VStack(alignment: .leading, spacing: 12) {
            // Interactive canvas
            GeometryReader { geo in
                let size = geo.size
                let scale = min(size.width, size.height) / (2.35 * (l1 + l2))
                let origin = CGPoint(x: size.width * 0.42, y: size.height * 0.72)

                let basePt = origin
                let elbowPt = CGPoint(x: origin.x + ik.elbowX * scale, y: origin.y - ik.elbowY * scale)
                let tipPt = CGPoint(x: origin.x + ik.tipX * scale, y: origin.y - ik.tipY * scale)
                let targetPt = CGPoint(x: origin.x + targetX * scale, y: origin.y - targetY * scale)

                ZStack {
                    Canvas { ctx, cSize in
                        // Subtle coordinate grid
                        let step: CGFloat = 28
                        var gridPath = Path()
                        var x: CGFloat = 0
                        while x < cSize.width {
                            gridPath.move(to: CGPoint(x: x, y: 0))
                            gridPath.addLine(to: CGPoint(x: x, y: cSize.height))
                            x += step
                        }
                        var y: CGFloat = 0
                        while y < cSize.height {
                            gridPath.move(to: CGPoint(x: 0, y: y))
                            gridPath.addLine(to: CGPoint(x: cSize.width, y: y))
                            y += step
                        }
                        ctx.stroke(gridPath, with: .color(Color(white: 0.10)), lineWidth: 1)

                        // Table baseline
                        var table = Path()
                        table.move(to: CGPoint(x: 0, y: origin.y))
                        table.addLine(to: CGPoint(x: cSize.width, y: origin.y))
                        ctx.stroke(table, with: .color(Color(white: 0.24)), lineWidth: 1)

                        // Outer workspace reach ring
                        let rOuter = (l1 + l2) * scale
                        let outerRect = CGRect(
                            x: origin.x - rOuter,
                            y: origin.y - rOuter,
                            width: rOuter * 2,
                            height: rOuter * 2
                        )
                        ctx.stroke(
                            Path(ellipseIn: outerRect),
                            with: .color(Color(white: 0.22)),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                        )

                        // Target crosshair
                        let tColor: Color = ik.clamped ? AppTheme.warn : Color(red: 0.95, green: 0.80, blue: 0.22)
                        var cross = Path()
                        cross.move(to: CGPoint(x: targetPt.x - 10, y: targetPt.y))
                        cross.addLine(to: CGPoint(x: targetPt.x + 10, y: targetPt.y))
                        cross.move(to: CGPoint(x: targetPt.x, y: targetPt.y - 10))
                        cross.addLine(to: CGPoint(x: targetPt.x, y: targetPt.y + 10))
                        ctx.stroke(cross, with: .color(tColor), lineWidth: 1.5)

                        let targetCircle = CGRect(x: targetPt.x - 6, y: targetPt.y - 6, width: 12, height: 12)
                        ctx.stroke(Path(ellipseIn: targetCircle), with: .color(tColor), lineWidth: 1.5)

                        // Arm links
                        var link1 = Path()
                        link1.move(to: basePt)
                        link1.addLine(to: elbowPt)
                        ctx.stroke(
                            link1,
                            with: .color(.white),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round)
                        )

                        var link2 = Path()
                        link2.move(to: elbowPt)
                        link2.addLine(to: tipPt)
                        ctx.stroke(
                            link2,
                            with: .color(Color(white: 0.78)),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )

                        // Wrist / gripper indicator
                        let wristAngle = wristPitchDeg * .pi / 180
                        let tipEnd = CGPoint(
                            x: tipPt.x + cos(wristAngle) * 18,
                            y: tipPt.y - sin(wristAngle) * 18
                        )
                        var tool = Path()
                        tool.move(to: tipPt)
                        tool.addLine(to: tipEnd)
                        ctx.stroke(
                            tool,
                            with: .color(AppTheme.ok),
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                        )

                        // Base block
                        let baseRect = CGRect(x: basePt.x - 16, y: basePt.y - 6, width: 32, height: 12)
                        ctx.fill(Path(roundedRect: baseRect, cornerRadius: 2), with: .color(Color(white: 0.35)))

                        // Joint dots
                        for (pt, rad, fill) in [
                            (basePt, CGFloat(6), Color.black),
                            (elbowPt, CGFloat(5), Color.black),
                            (tipPt, CGFloat(4), AppTheme.ok),
                        ] {
                            let r = CGRect(x: pt.x - rad, y: pt.y - rad, width: rad * 2, height: rad * 2)
                            ctx.fill(Path(ellipseIn: r), with: .color(fill))
                            ctx.stroke(Path(ellipseIn: r), with: .color(.white), lineWidth: 1.8)
                        }
                    }

                    // Overlay labels
                    VStack {
                        HStack {
                            Text("DRAG TARGET TO SOLVE IK")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(AppTheme.textSecondary)
                            Spacer()
                            if ik.clamped {
                                Text("LIMIT CLAMPED")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(AppTheme.warn)
                            } else {
                                Text("REACHABLE")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(AppTheme.ok)
                            }
                        }
                        Spacer()
                        HStack {
                            Text(String(format: "TIP  X %+.0f  Y %+.0f mm", ik.tipX, ik.tipY))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(AppTheme.textPrimary)
                            Spacer()
                            Text(String(format: "r = %.0f mm", ik.dist))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(AppTheme.textSecondary)
                        }
                    }
                    .padding(10)
                    .allowsHitTesting(false)
                }
                .background(Color(white: 0.03))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isDragging ? Color.white : AppTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let nx = (value.location.x - origin.x) / scale
                            let ny = (origin.y - value.location.y) / scale
                            targetX = min(max(nx, -340), 340)
                            targetY = min(max(ny, -60), 340)
                            applyIKToStore(q1Deg: q1Deg, q2Deg: q2Deg, q3Deg: q3Deg)
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
            }
            .frame(height: 390)

            // Wrist pitch slider
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("TOOL PITCH")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)
                    Spacer()
                    Text(String(format: "%+.0f°", wristPitchDeg))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppTheme.textPrimary)
                }
                Slider(value: $wristPitchDeg, in: -90...90, step: 1)
                    .tint(.white)
                    .onChange(of: wristPitchDeg) { _, _ in
                        applyIKToStore(q1Deg: q1Deg, q2Deg: q2Deg, q3Deg: q3Deg)
                    }
            }
            .padding(12)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(AppTheme.border, lineWidth: 1)
            )

            // Solved joint angles readout
            VStack(alignment: .leading, spacing: 8) {
                Text("SOLVED IK ANGLES")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)
                HStack(spacing: 8) {
                    IKAngleCard(label: robot.jointLabels[1], deg: q1Deg)
                    IKAngleCard(label: robot.jointLabels[2], deg: q2Deg)
                    IKAngleCard(label: robot.jointLabels[3], deg: q3Deg)
                }
                HStack(spacing: 8) {
                    Button("Preset: Front") {
                        applyPreset(x: l1 * 1.15, y: l2 * 0.65, pitch: 0)
                    }
                    .buttonStyle(CompactDarkButtonStyle())

                    Button("Preset: High") {
                        applyPreset(x: l1 * 0.45, y: l1 + l2 * 0.62, pitch: 35)
                    }
                    .buttonStyle(CompactDarkButtonStyle())

                    Button("Preset: Low") {
                        applyPreset(x: l1 * 1.25, y: 10, pitch: -45)
                    }
                    .buttonStyle(CompactDarkButtonStyle())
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

    private func applyPreset(x: Double, y: Double, pitch: Double) {
        let solved = solveIK(tx: x, ty: y)
        let nextQ1 = solved.theta1 * 180 / .pi
        let nextQ2 = solved.theta2 * 180 / .pi
        let nextQ3 = pitch - (nextQ1 + nextQ2)
        withAnimation(.spring(response: 0.30, dampingFraction: 0.8)) {
            targetX = x
            targetY = y
            wristPitchDeg = pitch
        }
        applyIKToStore(q1Deg: nextQ1, q2Deg: nextQ2, q3Deg: nextQ3)
    }

    private func applyIKToStore(q1Deg: Double, q2Deg: Double, q3Deg: Double) {
        guard var snap = store.states[robot] else { return }
        if snap.joints.count >= 4 {
            snap.joints[1] = q1Deg
            snap.joints[2] = q2Deg
            snap.joints[3] = q3Deg
            snap.modeText = "IK Solve"
            store.states[robot] = snap
            store.updateFK(for: robot)
        }
    }
}

private struct IKAngleCard: View {
    let label: String
    let deg: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)
            Text(String(format: "%+6.1f°", deg))
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(AppTheme.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }
}

private struct CompactDarkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(configuration.isPressed ? .black : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(configuration.isPressed ? Color.white : AppTheme.surfaceElevated)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

/// Live Mac 3D Sim (`/show`) & IK Explainer (`/kinematics`) embedded via WKWebView.
struct MacWebSimView: View {
    let robot: RobotID
    let path: String
    @EnvironmentObject private var store: RobotStore
    @State private var isScanning = false
    @State private var scanMessage: String? = nil

    private var isReachable: Bool {
        !store.demoMode && store.states[robot]?.status == .connected
    }

    var body: some View {
        if !isReachable {
            CardContainer {
                VStack(spacing: 12) {
                    Image(systemName: "desktopcomputer")
                        .font(.system(size: 26))
                        .foregroundColor(AppTheme.textSecondary)
                    Text("Live Mac \(path == "/kinematics" ? "IK Explainer" : "3D Sim")")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Text(store.demoMode
                         ? "Demo Mode is active. Tap below to automatically find your Mac on Wi-Fi, or keep using the offline Sim & IK tab."
                         : "Mac backend (\(store.macHost)) is currently unreachable. Make sure robotControl is open on your Mac.")
                        .font(.system(size: 12))
                        .foregroundColor(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)

                    Button {
                        isScanning = true
                        scanMessage = nil
                        Task {
                            let res = await store.autoDiscoverMac()
                            scanMessage = res.message
                            isScanning = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isScanning {
                                ProgressView()
                                    .tint(.black)
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "wifi")
                                    .font(.system(size: 12, weight: .bold))
                            }
                            Text(isScanning ? "Searching Mac…" : "Find & Connect Mac")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(isScanning)

                    if let scanMessage {
                        Text(scanMessage)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
            }
        } else {
            let port = (robot == .so101) ? store.lerobotPort : store.fairinoPort
            let urlString = "http://\(store.macHost.trimmingCharacters(in: .whitespacesAndNewlines)):\(port)\(path)"
            if let url = URL(string: urlString) {
                WebViewContainer(url: url)
                    .frame(height: 480)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
            } else {
                Text("Invalid Mac IP in Settings.")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(AppTheme.warn)
            }
        }
    }
}

private struct WebViewContainer: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if uiView.url != url {
            uiView.load(URLRequest(url: url))
        }
    }
}
