import SwiftUI
import TenderPresentation

struct DetailsView: View {
    @Bindable var model: MenuModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let rows = model.details.rows
            if !rows.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                    ForEach(rows) { row in
                        GridRow {
                            Text(row.label)
                                .foregroundStyle(.secondary)
                            Text(row.value)
                                .monospacedDigit()
                                .textSelection(.enabled)
                        }
                    }
                }
                .font(.caption)
            }
            Text("Connect to an Address")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack {
                TextField("Phone IP address", text: $model.hostText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(model.connectToTypedHost)
                Button("Connect", action: model.connectToTypedHost)
                    .disabled(model.typedEndpoint == nil)
            }
            if !model.recentEndpoints.isEmpty {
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
            Text(AppVersion.text)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
