# AGENTS.md

## Layout

- `mac/`: Swift package for the Mac side.
  - `TenderDomain`: models and ports. No Apple framework imports beyond Foundation.
  - `TenderApplication`: use cases. Depends only on `TenderDomain`.
  - `TenderAdapters`: OS implementations of the ports (virtual display, capture, encoding, sinks, input injection, window moves, hotkeys).
  - `CGVirtualDisplayBridge`: Objective-C declarations for the private `CGVirtualDisplay` API.
  - `TenderComposition`: shared wiring of adapters into application objects (`TenderAssembly`), used by both executables.
  - `TenderPresentation`: UI independent presentation logic for the menu (status text, endpoint parsing, shortcut and permission rows). Depends on `TenderApplication` and `TenderDomain` only.
  - `TenderApp`: the menu bar app (SwiftUI `MenuBarExtra`), the production composition root. Views stay thin; logic goes to `TenderPresentation` or `TenderApplication`.
  - `TenderCLI`: development composition root.
  - `scripts/build-app.sh`, `packaging/`, `VERSION`: builds and signs `build/Tender.app`. `VERSION` is the only place the app version lives.
- `android/`: Android side. Gradle modules `core/protocol`, `core/domain`, `core/application` (pure Kotlin JVM), `adapters/decoder`, `adapters/transport` (Android libraries), `app` (composition root).
- `docs/protocol.md` and `protocol-vectors/`: the wire protocol. Both test suites check the vectors.

## Rules

- Dependencies point inward: App and CLI to Composition, Presentation, Adapters and Application; Composition to Adapters and Application; Presentation to Application; Adapters and Application to Domain. Package targets enforce this.
- No code comments. Names and structure carry intent; explanations go in README or docs.
- Application logic is tested with fake ports. Pure adapter logic (such as `AnnexBFormatter` or `KeyCodes`) gets unit tests. `TenderDomainTests` covers pure domain mapping.
- Docs and developer facing messages are in English.

## Verify

```bash
cd mac && swift build && swift test
mac/scripts/build-app.sh
cd android && ./gradlew test assembleDebug
```
