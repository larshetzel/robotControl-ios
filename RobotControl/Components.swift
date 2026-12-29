import SwiftUI

struct BrandHeader: View {
    let statusText: String
    let statusColor: Color

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Text("LARSHETZELLABS")
                    .font(.system(size: 13.5, weight: .heavy))
                    .tracking(0.6)
                    .foregroundColor(AppTheme.textPrimary)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 6.5, height: 6.5)
                    .shadow(color: statusColor.opacity(0.6), radius: 3)
                Text(statusText)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundColor(AppTheme.textSecondary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(AppTheme.surface)
            .overlay(
                Capsule().stroke(AppTheme.border, lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(AppTheme.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.85))
                .frame(height: 0.5)
        }
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 5.5, height: 5.5)
            Text(text)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(color == Color(white: 0.45) ? AppTheme.textSecondary : color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(AppTheme.surfaceElevated)
        .overlay(
            Capsule().stroke(color.opacity(0.32), lineWidth: 1)
        )
    }
}

struct CardContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct SectionLabel: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundColor(AppTheme.textSecondary)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundColor(AppTheme.textPrimary)
            }
        }
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct SlidingSectionBar: View {
    @Binding var selection: DetailSection
    @Namespace private var pillNS

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(DetailSection.allCases) { sec in
                        let isActive = selection == sec
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                                selection = sec
                                proxy.scrollTo(sec, anchor: .center)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: sec.icon)
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(sec.rawValue)
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .foregroundColor(isActive ? .black : AppTheme.textSecondary)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background {
                                if isActive {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.white)
                                        .matchedGeometryEffect(id: "activeSectionPill", in: pillNS)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .id(sec)
                    }
                }
                .padding(4)
            }
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }
}

struct StopAllBar: View {
    let action: () -> Void
    @State private var flash = false

    var body: some View {
        Button {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            action()
            withAnimation(.easeOut(duration: 0.1)) { flash = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                withAnimation(.easeOut(duration: 0.2)) { flash = false }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 11.5, weight: .bold))
                Text("STOP ALL")
                    .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                    .tracking(1.0)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(flash ? AppTheme.dangerBright : AppTheme.danger)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.white.opacity(flash ? 0.45 : 0.14), lineWidth: 1)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(AppTheme.background.opacity(0.95))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border.opacity(0.85))
                .frame(height: 0.5)
        }
    }
}
