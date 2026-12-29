import SwiftUI

struct BrandHeader: View {
    let statusText: String
    let statusColor: Color

    var body: some View {
        HStack(spacing: 10) {
            Text("LARSHETZELLABS")
                .font(.system(size: 13, weight: .heavy))
                .tracking(0.55)
                .foregroundColor(AppTheme.textPrimary)

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
                Text(statusText)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(AppTheme.textSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(AppTheme.background)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(AppTheme.border)
                .frame(height: 1)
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
                .frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(color == Color(white: 0.45) ? AppTheme.textSecondary : color)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(AppTheme.surfaceElevated)
        .overlay(
            RoundedRectangle(cornerRadius: 2)
                .stroke(AppTheme.border, lineWidth: 1)
        )
    }
}

struct StopAllBar: View {
    let action: () -> Void
    @State private var flash = false

    var body: some View {
        Button {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.warning)
            action()
            withAnimation(.easeOut(duration: 0.12)) { flash = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                withAnimation(.easeOut(duration: 0.18)) { flash = false }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 12, weight: .bold))
                Text("STOP ALL")
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .tracking(0.8)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(flash ? Color(red: 0.95, green: 0.25, blue: 0.25) : AppTheme.danger)
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(AppTheme.background)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppTheme.border)
                .frame(height: 1)
        }
    }
}
