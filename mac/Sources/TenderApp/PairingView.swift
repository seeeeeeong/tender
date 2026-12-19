import SwiftUI
import TenderPresentation

struct PairingView: View {
    private static let codeSide: CGFloat = 260

    @Bindable var model: MenuModel
    let close: () -> Void

    var body: some View {
        let prompt = model.pairingPrompt
        VStack(spacing: 16) {
            if prompt.showsCode, let code = model.pairingCode {
                Image(decorative: code, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: Self.codeSide, height: Self.codeSide)
                    .accessibilityLabel("Pairing code")
            } else {
                Image(systemName: prompt.isDone ? "checkmark.circle.fill" : "qrcode")
                    .font(.system(size: 64))
                    .foregroundStyle(prompt.isDone ? .green : .secondary)
                    .frame(width: Self.codeSide, height: Self.codeSide / 2)
            }
            Text(prompt.title)
                .font(.title3.bold())
            Text(prompt.detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if !prompt.isDone {
                ProgressView()
                    .controlSize(.small)
            }
            if let problem = model.pairingProblem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                if prompt.showsCode {
                    Button("Copy Link", action: model.copyPairingLink)
                }
                Spacer()
                Button(prompt.isDone ? "Done" : "Cancel", action: close)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 340)
    }
}
