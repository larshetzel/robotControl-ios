import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: RobotStore
    @State private var showManualIP = false
    @State private var testResult: String = ""
    @State private var isTesting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel(title: "CONNECTION")

                // Automatic Bonjour Mac discovery card
                CardContainer {
                    SectionLabel(
                        title: "NEARBY MACS (AUTOMATIC)",
                        trailing: store.discoveredMacs.isEmpty ? "SEARCHING…" : "\(store.discoveredMacs.count) FOUND"
                    )

                    if store.discoveredMacs.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(0.85)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Looking for robotControl on Wi-Fi…")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                Text("Open robotControl.app on your Mac — it will appear here automatically without typing an IP.")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(AppTheme.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(store.discoveredMacs) { mac in
                                let isActive = !store.demoMode && store.macHost == mac.host
                                HStack(spacing: 10) {
                                    Image(systemName: "laptopcomputer")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(isActive ? AppTheme.ok : .white)
                                        .frame(width: 34, height: 34)
                                        .background(AppTheme.surfaceElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(mac.name)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.white)
                                        Text("\(mac.host) · :\(mac.fairinoPort) / :\(mac.lerobotPort)")
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundColor(AppTheme.textSecondary)
                                    }

                                    Spacer()

                                    Button(isActive ? "Connected" : "Connect") {
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                        Task { await store.connect(to: mac) }
                                    }
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(isActive ? AppTheme.ok : .black)
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(isActive ? AppTheme.surfaceElevated : Color.white)
                                    .overlay(
                                        Capsule().stroke(isActive ? AppTheme.ok.opacity(0.5) : Color.clear, lineWidth: 1)
                                    )
                                    .clipShape(Capsule())
                                    .buttonStyle(PressScaleButtonStyle())
                                }
                                .padding(10)
                                .background(AppTheme.surfaceElevated.opacity(0.6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(isActive ? AppTheme.ok.opacity(0.45) : AppTheme.border, lineWidth: 1)
                                )
                            }
                        }
                    }

                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        store.startBonjour()
                    } label: {
                        Label("Refresh Discovery", systemImage: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(AppTheme.surfaceElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }

                // Offline Sim / Demo Mode card
                CardContainer {
                    Toggle(isOn: $store.demoMode) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Offline Sim Mode")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Simulate all robots, IK, Record & VLA locally without a Mac")
                                .font(.system(size: 11.5))
                                .foregroundColor(AppTheme.textSecondary)
                        }
                    }
                    .tint(.white)
                    .onChange(of: store.demoMode) { _, _ in
                        Task { await store.refreshAll() }
                    }
                }

                // Collapsed Advanced Manual IP fallback
                CardContainer {
                    DisclosureGroup("Manual IP (Advanced)", isExpanded: $showManualIP) {
                        VStack(alignment: .leading, spacing: 10) {
                            LabeledField(title: "Host / IP", text: $store.macHost, placeholder: "192.168.178.88")

                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("FR3 / MYCOBOT")
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(AppTheme.textSecondary)
                                    TextField("8010", value: $store.fairinoPort, format: .number)
                                        .keyboardType(.numberPad)
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(10)
                                        .background(AppTheme.surfaceElevated)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(AppTheme.border, lineWidth: 1)
                                        )
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("SO-101")
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(AppTheme.textSecondary)
                                    TextField("8000", value: $store.lerobotPort, format: .number)
                                        .keyboardType(.numberPad)
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(10)
                                        .background(AppTheme.surfaceElevated)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .stroke(AppTheme.border, lineWidth: 1)
                                        )
                                }
                            }

                            Button {
                                isTesting = true
                                Task {
                                    let res = await store.testConnection()
                                    testResult = res
                                    isTesting = false
                                }
                            } label: {
                                Text(isTesting ? "Testing…" : "Test Connection")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(.black)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(PressScaleButtonStyle())

                            if !testResult.isEmpty {
                                Text(testResult)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(AppTheme.textSecondary)
                            }
                        }
                        .padding(.top, 10)
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppTheme.textSecondary)
                    .tint(.white)
                }
            }
            .padding(16)
        }
        .background(AppTheme.background)
        .onAppear {
            store.startBonjour()
        }
    }
}

private struct LabeledField: View {
    let title: String
    @Binding var text: String
    let placeholder: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundColor(AppTheme.textSecondary)
            TextField(placeholder, text: $text)
                .keyboardType(.numbersAndPunctuation)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 13, design: .monospaced))
                .foregroundColor(.white)
                .padding(10)
                .background(AppTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
        }
    }
}
