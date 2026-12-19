import SwiftUI
import TenderPresentation

@main
struct TenderMenuBarApp: App {
    @State private var model = MenuModel()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(model: model)
        } label: {
            Image(systemName: ConnectionStatus(state: model.state, now: .now).symbol.rawValue)
                .accessibilityLabel("Tender")
        }
        .menuBarExtraStyle(.window)
    }
}
