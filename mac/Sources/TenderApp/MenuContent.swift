import SwiftUI
import TenderPresentation

struct MenuContent: View {
    private static let permissionRefreshInterval: Duration = .seconds(2)

    @Bindable var model: MenuModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            status
            Divider()
            connection
            if !model.recentEndpoints.isEmpty {
                recents
            }
            Divider()
            shortcuts
            Divider()
            permissions
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 320)
        .task {
            while !Task.isCancelled {
                model.refreshSystemStatus()
                try? await Task.sleep(for: Self.permissionRefreshInterval)
            }
        }
    }

    private var status: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let status = ConnectionStatus(state: model.state, now: context.date)
            VStack(alignment: .leading, spacing: 4) {
                Label(status.title, systemImage: status.symbol.rawValue)
                    .font(.headline)
                ForEach(status.details, id: \.self) { detail in
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var connection: some View {
        HStack {
            TextField("Phone IP address", text: $model.hostText)
                .textFieldStyle(.roundedBorder)
                .onSubmit(model.connectToTypedHost)
            if ConnectionStatus(state: model.state, now: .now).isActive {
                Button("Disconnect", action: model.disconnect)
            } else {
                Button("Connect", action: model.connectToTypedHost)
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.typedEndpoint == nil)
            }
        }
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Recent")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(model.recentEndpoints, id: \.self) { endpoint in
                Button(EndpointText.text(for: endpoint)) {
                    model.connect(to: endpoint)
                }
                .buttonStyle(.link)
            }
        }
    }

    private var shortcuts: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ShortcutHint.all) { hint in
                HStack {
                    Text(hint.keys)
                        .monospaced()
                    Text(hint.action)
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
            }
        }
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(model.permissions) { row in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: row.isGranted ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .foregroundStyle(row.isGranted ? .green : .orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title)
                        Text(row.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let actionTitle = row.actionTitle {
                        Button(actionTitle) {
                            model.openSettings(for: row.kind)
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Launch at Login", isOn: Binding(
                get: { model.launchesAtLogin },
                set: { model.setLaunchesAtLogin($0) }
            ))
            if let problem = model.problem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            HStack {
                Text(AppVersion.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Quit Tender") {
                    Task { await model.quit() }
                }
                .keyboardShortcut("q")
            }
        }
    }
}
