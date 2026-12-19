import AppKit
import Observation
import TenderAdapters
import TenderApplication
import TenderComposition
import TenderDomain
import TenderPresentation

@MainActor
@Observable
final class MenuModel {
    private(set) var state: ConnectionState = .idle
    private(set) var recentEndpoints: [ViewerEndpoint] = []
    private(set) var permissions: [PermissionRow] = []
    private(set) var launchesAtLogin = false
    private(set) var problem: String?
    var hostText = ""

    @ObservationIgnored private let assembly = TenderAssembly()
    @ObservationIgnored private let coordinator: ConnectionCoordinator

    init() {
        coordinator = assembly.makeConnectionCoordinator()
        coordinator.onChange = { [weak self] in
            self?.syncWithCoordinator()
        }
        syncWithCoordinator()
        hostText = recentEndpoints.first.map(EndpointText.text(for:)) ?? ""
        refreshSystemStatus()
        do {
            try assembly.bindWindowShortcuts()
        } catch {
            problem = "Window shortcuts are unavailable: \(error.localizedDescription)"
        }
    }

    var typedEndpoint: ViewerEndpoint? {
        EndpointText.endpoint(from: hostText)
    }

    func connectToTypedHost() {
        guard let endpoint = typedEndpoint else {
            return
        }
        coordinator.connect(to: endpoint)
    }

    func connect(to endpoint: ViewerEndpoint) {
        hostText = EndpointText.text(for: endpoint)
        coordinator.connect(to: endpoint)
    }

    func disconnect() {
        coordinator.disconnect()
    }

    func refreshSystemStatus() {
        permissions = [
            PermissionRow(kind: .screenRecording, isGranted: ScreenRecordingPermission.isGranted),
            PermissionRow(kind: .accessibility, isGranted: AccessibilityPermission.isGranted(promptingIfMissing: false)),
        ]
        launchesAtLogin = LoginItem.isEnabled
    }

    func openSettings(for kind: PermissionRow.Kind) {
        switch kind {
        case .screenRecording:
            ScreenRecordingPermission.request()
            SystemSettingsPane.screenRecording.open()
        case .accessibility:
            _ = AccessibilityPermission.isGranted(promptingIfMissing: true)
            SystemSettingsPane.accessibility.open()
        }
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        do {
            try LoginItem.setEnabled(enabled)
            problem = nil
        } catch {
            problem = "Launch at Login could not be changed: \(error.localizedDescription)"
        }
        launchesAtLogin = LoginItem.isEnabled
    }

    func quit() async {
        await coordinator.shutDown()
        NSApplication.shared.terminate(nil)
    }

    private func syncWithCoordinator() {
        state = coordinator.state
        recentEndpoints = coordinator.recentEndpoints.endpoints
    }
}
