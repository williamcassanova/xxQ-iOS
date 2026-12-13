# xxQ Pad — native iOS LAN controller overlay

Experimental ARMSX2 source overlay, reviewed against upstream revision
`6dda8839a15d9f827809a21382163b9209b35ddb`.

The iPhone hosts the controller page on its Wi-Fi IPv4 address, port 8092.
Player 1 and Player 2 join using a local PIN. The page is embedded in the app,
and the emulator CPU-thread pump consumes separate, validated controller
states for PS2 ports 1 and 2. No Termux relay or a-Shell is required in
this architecture once a compatible IPA has been built and installed.

## Development

- `python3 apply.py /path/to/clean/ARMSX2` applies the overlay to the exact reviewed revision.
- `clang++ -std=c++17 -pthread test_state.cpp -o test_state && ./test_state` runs the portable controller-state tests.
- `node --check direct.js` checks the browser-side JavaScript syntax.

The preview-source directory is a partial test fixture, not a complete ARMSX2 checkout.
Build the patched full upstream source using its documented macOS/Xcode build
procedure. Keep the original app installed and use a separate bundle identifier.

## Intended workflow after successful iOS build

Settings > Game Controller > xxQ LAN Controller > Start. Use the displayed
address and PIN on each controller phone. Disable Multitap, and disconnect
physical controllers from those two slots to prevent conflicting inputs.
Allow iOS Local Network permission. Stop the listener when finished.

This HTTP server is for trusted local Wi-Fi only. It does not provide encrypted
traffic. It binds to the iPhone Wi-Fi interface and stops on background entry.
Network, iOS UI integration, native compilation and real device/game testing
are pending; portable state tests alone do not establish hardware compatibility.

The overlay is GPL-3.0-or-later as an ARMSX2 integration. Preserve upstream
copyright, license and notices when distributing a modified build.

## Remote Play preview
Start xxQ Remote Play before launching the game. It configures both normal PS2 ports as DualShock 2. Use Share screen and accept the system ReplayKit prompt. The server never captures the microphone and stops capture when backgrounded or stopped. It streams authenticated JPEG snapshots (480/640/960 maximum long edge, target 12 FPS) and experimental mono 24 kHz PCM app audio over a trusted local Wi-Fi network; no TLS or internet exposure. Browser audio requires tapping Sound. The same page provides all 16 DualShock 2 buttons, both sticks, adjustable control opacity and optional crop of a shared split-screen image. No independent game cameras. iOS compile and actual capture/input compatibility still require validation.

### Controller layout editor
Tap Edit layout, then drag any button or stick. Select a control to change size, opacity, visibility or remap it. Mapping swaps destinations so no duplicate assignments are produced. Save persists in browser localStorage by player and orientation; Cancel discards unsaved edits; Reset previews defaults until saved. Gameplay input is neutral while editing. Hidden controls appear as ghosts in the editor. Storage belongs to the browser origin (IP and port), so an IP change may need a new layout.
