import SwiftUI
import TenderPresentation

struct PermissionWarningView: View {
    let notice: PermissionNotice
    let openSettings: (PermissionRow.Kind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(notice.missing) { row in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title)
                            .fontWeight(.semibold)
                        Text(row.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if let actionTitle = row.actionTitle {
                        Button(actionTitle) {
                            openSettings(row.kind)
                        }
                        .controlSize(.small)
                    }
                }
            }
        }
        .padding(10)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
