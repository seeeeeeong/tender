import SwiftUI
import TenderPresentation

@main
struct TenderMenuBarApp: App {
    @State private var model = MenuModel()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(model: model)
        } label: {
            Image(nsImage: MenuBarIcon.image(for: ConnectionTone(state: model.state)))
                .accessibilityLabel("Tender")
        }
        .menuBarExtraStyle(.window)
    }
}
