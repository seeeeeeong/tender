import SwiftUI
import TenderPresentation

struct StatusBannerView: View {
    let banner: StatusBanner
    let perform: (StatusBanner.Action) -> Void

    var body: some View {
        let style = BannerStyle(tone: banner.tone)
        HStack(spacing: 10) {
            if banner.tone == .searching {
                ProgressView()
                    .controlSize(.small)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                if let subtitle = banner.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .opacity(0.85)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Button(banner.action.title) {
                perform(banner.action)
            }
            .buttonStyle(BannerButtonStyle(fill: style.buttonFill))
        }
        .foregroundStyle(style.foreground)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(style.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

private struct BannerStyle {
    let fill: Color
    let foreground: Color
    let buttonFill: Color

    init(tone: ConnectionTone) {
        switch tone {
        case .streaming:
            fill = Color(red: 0.12, green: 0.62, blue: 0.28)
            foreground = .white
            buttonFill = .white.opacity(0.22)
        case .failed:
            fill = Color(red: 0.86, green: 0.38, blue: 0.16)
            foreground = .white
            buttonFill = .white.opacity(0.22)
        case .idle, .searching:
            fill = .primary.opacity(0.07)
            foreground = .primary
            buttonFill = .primary.opacity(0.08)
        }
    }
}

private struct BannerButtonStyle: ButtonStyle {
    let fill: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.medium))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .fixedSize()
    }
}
