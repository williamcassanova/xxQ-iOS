<div align="center">

<img src="docs/images/banner.svg" alt="xxQ-iOS — Your Android. Your iOS development companion." width="100%">

**An experimental integration toolkit for authorized iOS development workflows on Android.**

[![Release](https://img.shields.io/github/v/release/williamcassanova/xxQ-iOS?include_prereleases&style=flat-square)](https://github.com/williamcassanova/xxQ-iOS/releases)
[![License](https://img.shields.io/github/license/williamcassanova/xxQ-iOS?style=flat-square)](LICENSE)
[![Checks](https://img.shields.io/github/actions/workflow/status/williamcassanova/xxQ-iOS/check.yml?branch=main&style=flat-square)](https://github.com/williamcassanova/xxQ-iOS/actions)
![Platform](https://img.shields.io/badge/platform-Android%20%2F%20Termux-34a853?style=flat-square)
![Status](https://img.shields.io/badge/status-experimental%20alpha-orange?style=flat-square)

[Alpha download](https://github.com/williamcassanova/xxQ-iOS/releases/tag/v0.1.0-alpha) · [Getting started](#getting-started) · [Commands](#commands) · [Compatibility](#compatibility) · [Releases](https://github.com/williamcassanova/xxQ-iOS/releases)

</div>

---

## Overview

xxQ is an open-source integration toolkit that brings selected iOS development workflows to Android through Termux and USB OTG. It combines existing signing, device communication and debugging tools behind a unified command-line interface.

The original prototype demonstrated IPA signing, USB installation and JIT activation with debugger detachment on an iPhone 12 Pro running iOS 26.3.1. The packaged alpha is intended for early testing and community feedback.

## At a glance

- **Platform:** Android ARM64, Termux and Ubuntu PRoot, with USB OTG.
- **Release:** 0.1.0-alpha; upstream tools are separately installed.
- **Validation:** Offline CLI and IPA tests. Original prototype hardware evidence is recorded separately from packaged-alpha validation.
- **Scope:** Authorized devices and applications only. Normal Apple account and device trust requirements still apply.

![Actual read-only xxQ CLI output showing version and selected help commands](docs/images/cli.svg)

*Actual offline CLI output, rendered as a terminal illustration. It does not show an attached device or a successful hardware operation.*

## Features

| Capability | Description |
| :--- | :--- |
| IPA signing | Sign authorized IPA packages through the upstream Apple Account signer. |
| USB installation | Install valid signed packages on a trusted, connected iOS device. |
| Device management | Discover devices, request pairing and list installed user apps. |
| JIT activation | Experimental ARMSX2 adapter with local calibration and detach verification. |
| Diagnostics | Check runtime dependencies without displaying account credentials. |
| Package validation | Check IPA metadata and archive integrity; refuse to overwrite existing signing output. |

## Getting started

**Requirements:** Android with USB host/OTG support, Termux and Termux:API, ARM64 Ubuntu via PRoot, a compatible trusted iOS device, and separately installed upstream dependencies.

Read the [complete setup guide](docs/SETUP.md) before attempting signing or JIT.

```bash
git clone https://github.com/williamcassanova/xxQ-iOS.git
cd xxQ-iOS
bash install.sh
xxq setup
xxq doctor
```

The installer registers the local CLI. It does **not** automatically download every dependency.

### Signing and installation

Connect and unlock your iPhone. Accept the standard USB permission and iOS Trust prompts.

```bash
xxq devices
xxq pair
xxq account
xxq sign MyApp.ipa
xxq install MyApp-Signed.ipa
```

Authentication is handled by PlumeSign. Apple provisioning restrictions, account limits and app compatibility still apply.

### Experimental JIT

```bash
xxq jit ps2
```

The public alpha requires local UI calibration fixtures and JITserver 1.2.0. See the setup guide. Wait for successful debugger detachment and confirm JIT in the emulator before disconnecting USB. App termination may require reactivation.

## Commands

| Command | Purpose |
| :--- | :--- |
| `xxq setup` | Prepare local directories and check dependencies |
| `xxq doctor` | Diagnose runtime readiness |
| `xxq devices` | Discover trusted USB devices |
| `xxq pair` | Request standard device pairing |
| `xxq account` | Open upstream account login |
| `xxq sign INPUT.ipa [OUTPUT.ipa]` | Sign a package |
| `xxq install SIGNED.ipa` | Install a signed package |
| `xxq apps` | List user applications |
| `xxq jit ps2` | Experimental ARMSX2 JIT activation |
| `xxq version` | Print the toolkit version |

## Architecture

![xxQ architecture: Android, Termux, Ubuntu PRoot, USBMuxD and trusted iOS device](docs/architecture.svg)

## Compatibility

| Environment | Evidence |
| :--- | :--- |
| iPhone 12 Pro / A14 / iOS 26.3.1 | Original prototype tested |
| ARMSX2 2.5.2 | Original signing, installation and JIT workflow tested |
| Packaged xxQ alpha | CLI readiness and offline tests passed locally |
| Other devices, iOS versions and IPA packages | Not yet validated |

This is an experimental release, not a universal IPA signer or permanent JIT solution. Fresh-install and full packaged hardware tests remain pending.

## Development

```bash
bash -n xxq
bash -n install.sh
python3 -m unittest discover -s tests -v
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for reporting bugs and submitting changes, and [CHANGELOG.md](CHANGELOG.md) for release history.

## Roadmap

- [ ] Reproducible dependency setup
- [ ] Full packaged hardware validation
- [ ] Device-independent JIT calibration
- [ ] Broader device and iOS compatibility testing
- [ ] Improved interactive CLI

## Security and privacy

Use xxQ only with devices and applications you own or have permission to manage. Credentials, signing keys, pairing records and private logs must remain local. No xxQ authentication server is required. Read [SECURITY.md](SECURITY.md) before sharing diagnostic information.

## Acknowledgments and license

xxQ integrates independently maintained tools, including [PlumeSign](https://github.com/claration/Impactor), [termux-usbmuxd](https://github.com/usedoperative-sudo/termux-usbmuxd), [libimobiledevice](https://libimobiledevice.org/) and [JITserver](https://github.com/CelloSerenity/JITserver).

Original xxQ source code is released under the [MIT License](LICENSE). Third-party tools retain their respective licenses and are not bundled. See [THIRD_PARTY.md](THIRD_PARTY.md).

xxQ is an independent community project and is not affiliated with Apple or the upstream developers.
