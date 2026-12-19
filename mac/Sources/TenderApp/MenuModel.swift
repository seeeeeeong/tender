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
    private static let pixelsPerModule = 8

    private(set) var state: ConnectionState = .idle
    private(set) var recentEndpoints: [ViewerEndpoint] = []
    private(set) var preferences = StreamPreferences.standard
    private(set) var phones: [PairedPhone] = []
    private(set) var invitation: PairingInvitation?
    private(set) var pairingCode: CGImage?
    private(set) var newlyPaired: PairedPhone?
    private(set) var pairingProblem: String?
    private(set) var permissions: [PermissionRow] = []
    private(set) var launchesAtLogin = false
    private(set) var problem: String?
    private(set) var phoneScreenRow = PhoneScreenRow(state: .checking)
    var hostText = ""

    @ObservationIgnored private let assembly = TenderAssembly()
    @ObservationIgnored private let coordinator: ConnectionCoordinator
    @ObservationIgnored private let phoneScreen: PhoneScreenController
    @ObservationIgnored private lazy var pairingWindow = PairingWindowController(model: self)

    init() {
        coordinator = assembly.makeConnectionCoordinator()
        phoneScreen = assembly.makePhoneScreen()
        phoneScreen.onChange = { [weak self] in
            self?.syncWithPhoneScreen()
        }
        coordinator.onChange = { [weak self] in
            self?.syncWithCoordinator()
        }
        assembly.pairing.onChange = { [weak self] in
            self?.syncWithPairing()
        }
        syncWithCoordinator()
        syncWithPairing()
        coordinator.connectAutomatically()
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

    func connectAutomatically() {
        coordinator.connectAutomatically()
    }

    func disconnect() {
        coordinator.disconnect()
    }

    func setMode(_ mode: StreamMode) {
        coordinator.setMode(mode)
    }

    func setTextSize(_ textSize: TextSize) {
        coordinator.setTextSize(textSize)
    }

    var shortcutHints: [ShortcutHint] {
        ShortcutHint.hints(for: preferences.mode)
    }

    func phoneRows(now: Date) -> [PairedPhoneRow] {
        PairedPhoneRow.rows(for: phones, state: state, now: now)
    }

    var pairingPrompt: PairingPrompt {
        PairingPrompt(invitation: invitation, newlyPaired: newlyPaired, state: state)
    }

    func showPairing() {
        pairingWindow.show()
    }

    func beginPairing() {
        let invitation = coordinator.beginPairing()
        pairingCode = QRCode(encoding: invitation.uri)?.image(pixelsPerModule: Self.pixelsPerModule)
        syncWithPairing()
    }

    func endPairing() {
        coordinator.endPairing()
        pairingCode = nil
    }

    func copyPairingLink() {
        guard let invitation else {
            return
        }
        copy(invitation.uri)
    }

    func refreshPhoneScreen() async {
        await phoneScreen.refresh()
    }

    func showPhoneScreen(_ phone: AttachedPhone) {
        phoneScreen.show(phone)
    }

    func hidePhoneScreen() {
        phoneScreen.hide()
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func forget(_ phone: DeviceID) {
        coordinator.forget(phone)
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
        phoneScreen.hide()
        await coordinator.shutDown()
        NSApplication.shared.terminate(nil)
    }

    private func syncWithCoordinator() {
        state = coordinator.state
        preferences = coordinator.preferences
        recentEndpoints = coordinator.recentEndpoints.endpoints
        phoneScreen.setMirroring(coordinator.isMirroring)
    }

    private func syncWithPhoneScreen() {
        phoneScreenRow = PhoneScreenRow(state: phoneScreen.state, problem: phoneScreen.problem)
    }

    private func syncWithPairing() {
        let pairing = assembly.pairing
        phones = pairing.phones
        invitation = pairing.invitation
        newlyPaired = pairing.newlyPaired.flatMap(pairing.phone)
        pairingProblem = pairing.problem
    }
}
