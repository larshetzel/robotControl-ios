import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: RobotStore
    @State private var testResult: String = ""
    @State private var isTesting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("SETTINGS")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundColor(AppTheme.textSecondary)

                // Demo Mode card
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $store.demoMode) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Demo Mode")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(AppTheme.textPrimary)
                            Text("Simulate all robots locally without a Mac")
                                .font(.system(size: 11.5))
                                .foregroundColor(AppTheme.textSecondary)
                        }
                    }
                    .tint(.white)
                    .onChange(of: store.demoMode) { _, _ in
                        Task { await store.refreshAll() }
                    }
                }
                .padding(14)
                .background(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(AppTheme.border, lineWidth: 1)
                )

                // Mac connection card
                VStack(alignment: .leading, spacing: 12) {
                    Text("MAC BACKEND (WI-FI)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppTheme.textSecondary)

                    LabeledField(title: "Mac LAN IP", text: $store.macHost, placeholder: "192.168.178.20")

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("FR3 / MYCOBOT PORT")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(AppTheme.textSecondary)
                            TextField("8010", value: $store.fairinoPort, format: .number)
                                .keyboardType(.numberPad)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(10)
                                .background(AppTheme.surfaceElevated)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("SO-101 PORT")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(AppTheme.textSecondary)
                            TextField("8000", value: $store.lerobotPort, format: .number)
                                .keyboardType(.numberPad)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(10)
                                .background(AppTheme.surfaceElevated)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                        }
                    }

                    Button {
                        isTesting = true
                        Task {
                            let res = await store.autoDiscoverMac()
                            testResult = res.message
                            isTesting = false
                        }
                    } label: {
                        HStack {
                            if isTesting {
                                ProgressView()
                                    .tint(.black)
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "wifi")
                                    .font(.system(size: 12, weight: .bold))
                            }
                            Text(isTesting ? "Searching Mac…" : "Auto-Find & Connect Mac")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(isTesting)

                    Button {
                        isTesting = true
                        Task {
                            let res = await store.testConnection()
                            testResult = res
                            isTesting = false
                        }
                    } label: {
                        Text("Test Current IP")
                            .font(.system(size: 12.5, weight: .semibold))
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
                    .disabled(isTesting)

                    if !testResult.isEmpty {
                        Text(testResult)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(AppTheme.textSecondary)
                    }
                }
                .padding(14)
                .background(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(AppTheme.border, lineWidth: 1)
                )

                Text("Note: For Wi-Fi access from iPhone, run your Mac backend with --host 0.0.0.0 so it accepts connections from your local network.")
                    .font(.system(size: 11))
                    .foregroundColor(AppTheme.textSecondary)
                    .padding(.horizontal, 2)
            }
            .padding(16)
        }
        .background(AppTheme.background)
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
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
        }
    }
}
