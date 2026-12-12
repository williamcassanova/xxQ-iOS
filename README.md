# xxQ

**Sign. Install. Debug. Anywhere.**

An experimental Android/Termux command-line toolkit for working with your own trusted iOS device over USB, without a desktop computer.

## Quick start

Read [Setup](docs/SETUP.md) first. This alpha requires Termux, Termux:API, USB OTG and an ARM64 Ubuntu PRoot environment. Upstream tools must be installed separately.

```sh
bash install.sh
xxq setup
xxq devices
xxq pair
xxq account
xxq sign MyApp.ipa
xxq install MyApp-Signed.ipa
xxq jit ps2
```

Use IPA files you own or are authorized to install. Apple account and provisioning restrictions still apply. No jailbreak or permanent JIT is promised.

## Status

- Original prototype: signing and USB installation tested with ARMSX2 2.5.2; JIT activation and debugger detachment reported working on iPhone 12 Pro / iOS 26.3.1.
- This packaged alpha: command wrappers and offline checks; fresh installation and end-to-end hardware validation are pending.
- JIT automation currently targets ARMSX2 and the JITserver 1.2.0 interface only. It is not a general-purpose debugger.
- Disconnect USB only after detach is confirmed and the emulator reports JIT enabled. Relaunching the app can require activation again.
- Existing files and Apple account sessions are never copied into this repository.

## Design

Android USB permission → termux-usbmuxd → loopback USB bridge → Ubuntu PRoot → PlumeSign / ideviceinstaller / JITserver.

xxQ is an independent integration, not affiliated with Apple or the upstream developers. See [third-party notices](THIRD_PARTY.md) and [security guidance](SECURITY.md).

## License
Original xxQ code: MIT. Separately installed upstream tools retain their own terms. The automated JIT adapter requires local UI calibration fixtures; they are not included in the public repository.
