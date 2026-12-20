import SwiftUI
import TenderPresentation

struct MenuContent: View {
    private static let permissionRefreshInterval: Duration = .seconds(2)

    @Bindable var model: MenuModel
    @State private var showsDetails = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                StatusBannerView(banner: model.banner(now: context.date), perform: model.perform)
            }
            if model.permissionNotice.isVisible {
                PermissionWarningView(notice: model.permissionNotice, openSettings: model.openSettings)
            }
            DisplayOptionsView(options: model.displayOptions, setMode: model.setMode, setTextSize: model.setTextSize)
            Divider()
            PhoneListView(model: model)
            Divider()
            launchAtLogin
            if let problem = model.problem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            footer
            if showsDetails {
                DetailsView(model: model)
            }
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

    private var launchAtLogin: some View {
        HStack {
            Text("Launch at Login")
            Spacer()
            Toggle("Launch at Login", isOn: Binding(get: { model.launchesAtLogin }, set: model.setLaunchesAtLogin))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }

    private var footer: some View {
        HStack {
            Button {
                withAnimation(.snappy) {
                    showsDetails.toggle()
                }
            } label: {
                HStack(spacing: 3) {
                    Text("Details")
                    Image(systemName: "chevron.right")
                        .imageScale(.small)
                        .rotationEffect(.degrees(showsDetails ? 90 : 0))
                }
            }
            Spacer()
            Button("Quit Tender") {
                Task { await model.quit() }
            }
            .keyboardShortcut("q")
        }
        .buttonStyle(.plain)
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
