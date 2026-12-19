# AGENTS.md

## Layout

- `mac/`: Swift package for the Mac side.
  - `TenderDomain`: models and ports. No Apple framework imports beyond Foundation.
  - `TenderApplication`: use cases. Depends only on `TenderDomain`.
  - `TenderAdapters`: OS implementations of the ports (virtual display, capture, encoding, sinks, input injection, window moves, hotkeys).
  - `CGVirtualDisplayBridge`: Objective-C declarations for the private `CGVirtualDisplay` API.
  - `TenderCLI`: development composition root.
- `android/`: Android side. Gradle modules `core/protocol`, `core/domain`, `core/application` (pure Kotlin JVM), `adapters/decoder`, `adapters/transport` (Android libraries), `app` (composition root).
- `docs/protocol.md` and `protocol-vectors/`: the wire protocol. Both test suites check the vectors.

## Rules

- Dependencies point inward: App and CLI to Adapters and Application, Adapters and Application to Domain. Package targets enforce this.
- No code comments. Names and structure carry intent; explanations go in README or docs.
- Application logic is tested with fake ports. Pure adapter logic (such as `AnnexBFormatter` or `KeyCodes`) gets unit tests. `TenderDomainTests` covers pure domain mapping.
- Docs and developer facing messages are in English.

## Verify

```bash
cd mac && swift build && swift test
cd android && ./gradlew test assembleDebug
```
