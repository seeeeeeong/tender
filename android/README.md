# Tender for Android

The phone side of Tender: a TCP server on port `7420` that accepts only paired Macs, decodes their H.264 stream into a `SurfaceView` and sends touch and keyboard input back.

## Modules

| Module | Role |
|---|---|
| `core:protocol` | Messages, handshake and AES-GCM sealing (pure Kotlin) |
| `core:domain` | Models and ports (pure Kotlin) |
| `core:application` | `ViewerSession`, pairing, gesture and keyboard interpretation (pure Kotlin) |
| `adapters:decoder` | `MediaCodec` low latency decoder |
| `adapters:transport` | TCP server, handshake, sealed framing |
| `adapters:pairing` | Pairings encrypted with an Android Keystore key |
| `adapters:network` | Local addresses, connectivity watching, NSD advertising |
| `app` | Activity, waiting screen, streaming controls, composition root |

Dependencies point inward; core modules have no Android imports.

## Build and run

JDK 21 and the Android SDK (compileSdk 36). Add `local.properties` with `sdk.dir=…` if `ANDROID_HOME` is not set.

```bash
./gradlew test assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

Release builds use R8. To sign one, add a gitignored `keystore.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`, then run `./gradlew assembleRelease`.

Over USB the Mac can also reach the phone with `adb forward tcp:7420 tcp:7420`.

## Logs

```bash
adb logcat -s TenderLink TenderDecoder TenderDiscovery TenderPairing
```
