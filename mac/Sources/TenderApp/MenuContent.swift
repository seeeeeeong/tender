import SwiftUI
import TenderDomain
import TenderPresentation

struct MenuContent: View {
    private static let permissionRefreshInterval: Duration = .seconds(2)

    @Bindable var model: MenuModel
    @State private var showsAdvanced = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            status
            Divider()
            phones
            DisclosureGroup("Connect to an Address", isExpanded: $showsAdvanced) {
                VStack(alignment: .leading, spacing: 8) {
                    connection
                    if !model.recentEndpoints.isEmpty {
                        recents
                    }
                }
                .padding(.top, 6)
            }
            .font(.callout)
            Divider()
            display
            Divider()
            phoneScreen
            if !model.shortcutHints.isEmpty {
                Divider()
                shortcuts
            }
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
                await model.refreshPhoneScreen()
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

    private var phones: some View {
        VStack(alignment: .leading, spacing: 8) {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(model.phoneRows(now: context.date)) { row in
                        HStack(alignment: .firstTextBaseline) {
                            Image(systemName: row.isStreaming ? "iphone.radiowaves.left.and.right" : "iphone")
                                .foregroundStyle(row.isStreaming ? .green : .secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name)
                                Text(row.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Forget") {
                                model.forget(row.id)
                            }
                            .controlSize(.small)
                        }
                    }
                }
            }
            if model.phones.isEmpty {
                Text("No paired phones yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button("Pair a Phone…", action: model.showPairing)
                Spacer()
                if ConnectionStatus(state: model.state, now: .now).isActive {
                    Button("Disconnect", action: model.disconnect)
                } else {
                    Button("Connect", action: model.connectAutomatically)
                        .disabled(model.phones.isEmpty)
                }
            }
        }
    }

    private var connection: some View {
        HStack {
            TextField("Phone IP address", text: $model.hostText)
                .textFieldStyle(.roundedBorder)
                .onSubmit(model.connectToTypedHost)
            Button("Connect", action: model.connectToTypedHost)
                .disabled(model.typedEndpoint == nil)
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

    private var display: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Phone", selection: Binding(get: { model.preferences.mode }, set: model.setMode)) {
                ForEach(StreamMode.allCases, id: \.self) { mode in
                    Text(StreamOptionText.title(for: mode)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            Text(StreamOptionText.detail(for: model.preferences.mode))
                .font(.caption)
                .foregroundStyle(.secondary)
            if model.preferences.mode == .extend {
                Picker("Text", selection: Binding(get: { model.preferences.textSize }, set: model.setTextSize)) {
                    ForEach(TextSize.allCases, id: \.self) { textSize in
                        Text(StreamOptionText.title(for: textSize)).tag(textSize)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var phoneScreen: some View {
        let row = model.phoneScreenRow
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                switch row.action {
                case .unavailable:
                    Button(row.title) {}
                        .disabled(true)
                case let .show(phone):
                    Button(row.title) {
                        model.showPhoneScreen(phone)
                    }
                case let .choose(choices):
                    Menu(row.title) {
                        ForEach(choices) { choice in
                            Button(choice.title) {
                                model.showPhoneScreen(choice.phone)
                            }
                        }
                    }
                    .fixedSize()
                case .hide:
                    Button(row.title, action: model.hidePhoneScreen)
                case let .copy(command):
                    Text(row.title)
                    Spacer()
                    Button(row.copyTitle) {
                        model.copy(command)
                    }
                    .controlSize(.small)
                }
            }
            if let detail = row.detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
    }

    private var shortcuts: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(model.shortcutHints) { hint in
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
