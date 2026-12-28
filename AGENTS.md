# AGENTS.md

## Layout

- `mac/`: Swift package for the Mac side.
  - `TenderDomain`: models and ports. No Apple framework imports beyond Foundation. Pairing values (`DeviceID`, `PairingKey`, `PairedPhone`, `PairingInvitation` with the pairing URI, `LinkCredentials`), `PhoneRoute` and the typed `LinkError` live here. `StreamPreferences` (extend or mirror, text size), `GeometryPolicy` (virtual display points from phone pixels and text size) and `StreamLayout` separate the display geometry (points, always 2x) from the stream size (pixels sent in STREAM_START).
  - `TenderProtocol`: the wire format and its cryptography (`MacHandshake`, `HandshakeCrypto`, `MessageSealer`, `MessageOpener`). CryptoKit is used here because the handshake and sealing are deterministic protocol functions checked byte for byte against `protocol-vectors/`; randomness is passed in, never drawn here.
  - `TenderApplication`: use cases. Depends only on `TenderDomain`. `PairingService` (Mac id, pending key, paired phone records), `CandidateRoutes` and `CandidateRacer` (discovery order and the staggered race), `PhoneConnector` (plan, race, bind, open), `ConnectionCoordinator` (automatic or manual target, reconnect backoff, remembered stream preferences) and `ViewerSession` (one connection: extend or mirror layout, input, latency; preference changes arrive in the same ordered loop as phone events).
  - `TenderAdapters`: OS implementations of the ports (virtual display, main display lookup, capture, encoding, sinks, input injection, window moves, hotkeys, `TCPViewerLink` with the handshake and sealing, Keychain stores, UserDefaults stores, `SecureRandom`, Bonjour browsing, default gateway lookup, QR rendering).
  - `CGVirtualDisplayBridge`: Objective-C declarations for the private `CGVirtualDisplay` API.
  - `TenderComposition`: shared wiring of adapters into application objects (`TenderAssembly`), used by both executables.
  - `TenderPresentation`: UI independent presentation logic for the menu (status banner and tone, connection details, mode tiles and text size segments, endpoint parsing, shortcut hint, phone rows and the permission notice). Depends on `TenderApplication` and `TenderDomain` only.
  - `TenderApp`: the menu bar app (SwiftUI `MenuBarExtra`), the production composition root. Views stay thin; logic goes to `TenderPresentation` or `TenderApplication`.
  - `TenderCLI`: development composition root.
  - `scripts/build-app.sh`, `packaging/`, `VERSION`: builds and signs `build/Tender.app`. `VERSION` is the only place the app version lives. `scripts/make-icon.sh` renders `packaging/AppIcon.svg` into the checked in `packaging/AppIcon.icns` (needs `rsvg-convert`). `scripts/notarize.sh` builds and signs the app, has Apple notarize it and packs it into `build/Tender-<version>.dmg`. It uploads through the developer account signed in to Xcode, so it needs no saved password. The disk image itself stays unsigned, because a signed one would have to be notarized as well.
- `android/`: Android side. Gradle modules `core/protocol`, `core/domain`, `core/application` (pure Kotlin JVM), `adapters/decoder`, `adapters/transport`, `adapters/pairing`, `adapters/network` (Android libraries), `app` (composition root). `e2e/emulator.sh` runs in CI: it opens the release APK on an emulator, has an unknown Mac turned away, opens the code scanner and saves pictures. `app/proguard-rules.pro` keeps the constructors of the scanner library's component registrars: the library creates them by name, R8 removes them otherwise, and the release app then crashes when the scanner opens. The release key is read from `keystore.properties`, which is never committed.
- `protocol-vectors/`: wire protocol samples that both test suites check. The prose spec lives in `docs/protocol.md`, kept locally and not committed.

## Rules

- Dependencies point inward: App and CLI to Composition, Presentation, Adapters and Application; Composition to Adapters and Application; Presentation to Application; Adapters and Application to Domain. Package targets enforce this.
- No code comments. Names and structure carry intent; explanations go in README or docs.
- Every link authenticates in two steps: `authenticate()` verifies the phone's challenge without sending a proof, `open()` sends AUTH_PROOF and starts the sealed stream. Only the race winner is opened.
- Application logic is tested with fake ports. Pure adapter logic (such as `AnnexBFormatter` or `KeyCodes`) gets unit tests. `TenderDomainTests` covers pure domain mapping.
- Docs and developer facing messages are in English.
- Development runs of `tender-cli` can set `TENDER_KEYCHAIN_SERVICE` to keep their pairings out of the app's Keychain items.

## Development

`tender-cli` is the development composition root: test windows, protocol tracing and pairing without the app.

```bash
cd mac && swift build
.build/debug/tender-cli pair
.build/debug/tender-cli stream [--host IP] [--mirror] [--text larger|default|more-space] [--motion | --typing] [--trace]
.build/debug/tender-cli phones
.build/debug/tender-cli forget <phone id>
```

Set `TENDER_KEYCHAIN_SERVICE` to keep development pairings apart from the app's. `docs/` and `design/` are local notes and mockups and are not committed.

## Verify

```bash
cd mac && swift build && swift test
mac/scripts/build-app.sh
cd android && ./gradlew test assembleDebug
```
