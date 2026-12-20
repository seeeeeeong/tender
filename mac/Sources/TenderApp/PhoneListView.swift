import SwiftUI
import TenderPresentation

struct PhoneListView: View {
    @Bindable var model: MenuModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Phones")
                .textCase(.uppercase)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            TimelineView(.periodic(from: .now, by: 30)) { context in
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(model.phoneRows(now: context.date)) { row in
                        PhoneRowView(
                            row: row,
                            connect: model.connectAutomatically,
                            forget: { model.forget(row.id) }
                        )
                    }
                }
            }
            Button("+ Pair a Phone…", action: model.showPairing)
                .buttonStyle(.link)
        }
    }
}

private struct PhoneRowView: View {
    let row: PairedPhoneRow
    let connect: () -> Void
    let forget: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(row.isStreaming ? Color.green : Color.secondary.opacity(0.5))
                .frame(width: 7, height: 7)
            Text(row.name)
                .lineLimit(1)
            Spacer()
            Menu {
                Text(row.detail)
                if row.offersConnect {
                    Button("Connect", action: connect)
                }
                Divider()
                Button("Forget", role: .destructive, action: forget)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Options for \(row.name)")
        }
        .help(row.detail)
    }
}
