# Setup

## 1. Requirements

Install Termux and its matching Termux:API companion from a trusted distribution source. Your Android device must support USB host/OTG. Connect only your own iPhone, unlock it and accept the normal Trust prompt. Developer Mode and developer disk image support depend on iOS and upstream tools.

In Termux:

```sh
pkg install python proot-distro git termux-api libimobiledevice usbmuxd coreutils
proot-distro install ubuntu
proot-distro login ubuntu
apt update
apt install -y ideviceinstaller xvfb xdotool imagemagick python3 python3-pil libgl1-mesa-dri
exit
```

If Ubuntu already exists, do not reinstall it. Package names and availability may differ by release.

## 2. Upstream tools

Runtime tools belong outside the Git repository under ~/.local/share/xxq/tools. Obtain them directly from the linked official upstream releases and verify published hashes before executing.

- https://github.com/usedoperative-sudo/termux-usbmuxd — install its documented Termux helper as tools/termux-usbmuxd.
- https://github.com/claration/Impactor/releases — obtain the Linux ARM64 PlumeSign CLI (prototype used 2.7.3), save as tools/plumesign and make executable.
- https://github.com/CelloSerenity/JITserver/releases/tag/1.2.0 — obtain Linux AArch64 AppImage and extract it inside Ubuntu with --appimage-extract. Place the resulting squashfs-root directory at tools/jitserver (AppRun must exist). Review upstream licensing.

Do not put login credentials, downloaded apps or device pairing material in the project tree.

```sh
bash install.sh
xxq setup
xxq doctor
```

This is a manual dependency setup, not a fully automatic installer. The prototype's existing tools can be linked into the runtime directory locally instead of downloaded again.

## 3. Usage

Run xxq devices to check USB connectivity and xxq pair to request trust. Run xxq account for upstream account login, then xxq sign and xxq install with an authorized IPA. Signing may fail when Apple account limits are reached. Existing output files are not overwritten.

Run xxq jit ps2 only when you are ready to launch ARMSX2. Save your game before running it. Wait for detach confirmation and check the iOS app before unplugging.

The alpha uses visual matching of the pinned JITserver interface. If the UI, display scale, app order or script differs, activation can fail. Check private runtime logs locally; never post them unredacted.

XXQ_DATA_HOME, XXQ_DISTRO and XXQ_USB_PORT can override the runtime path, Ubuntu distro name and loopback USB port. Do not expose USBMuxD to the public network.

## Experimental JIT calibration
The automated PS2 adapter requires local UI templates named assets/ui-reference.png and assets/detach-reference.png, using a 1024×768 virtual display and JITserver 1.2.0. These are intentionally excluded from Git. Until a clean calibration utility is available, use the upstream JITserver interface to enable JIT and confirm debugger detach. The original working local prototype retains its fixtures.
