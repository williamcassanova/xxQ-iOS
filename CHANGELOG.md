# Changelog

## 0.1.0-alpha — 2026-12-13

Initial public preview.

### Added
- Unified Termux CLI for device discovery, pairing, Apple Account login, IPA signing, USB installation and app listing.
- Experimental ARMSX2 JIT adapter with debugger detach verification.
- IPA metadata and archive integrity checks.
- Local runtime isolation, output overwrite protection and dependency diagnostics.
- Setup documentation, MIT license, third-party notices and offline CI.

### Validation
- Three offline IPA validation tests passed locally.
- Original prototype demonstrated signing, installation and JIT on iPhone 12 Pro / iOS 26.3.1.

### Known limitations
- Upstream dependencies require separate installation.
- Public JIT automation requires local calibration fixtures.
- Fresh-install and end-to-end packaged hardware tests remain pending.
- Compatibility with every IPA, iOS version or device is not guaranteed.
