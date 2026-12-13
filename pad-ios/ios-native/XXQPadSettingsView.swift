// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import Combine

struct XXQPadSettingsView: View {
    @State private var status = "Offline"
    @State private var videoStatus = "Video off"
    @State private var quality = 640
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("xxQ Remote Play").font(.headline)
            Text("Connect two phones on trusted Wi-Fi. Start the server, then enable screen sharing and accept the iOS prompt. Both normal PS2 ports are configured as DualShock 2.")
                .font(.caption).foregroundStyle(.secondary)
            Text(status).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
            Picker("Video quality", selection: $quality) {
                Text("Low").tag(480)
                Text("Balanced").tag(640)
                Text("High").tag(960)
            }.pickerStyle(.segmented)
            .onChange(of: quality) { _, value in ARMSX2Bridge.xxqVideoQuality(value) }
            Text(videoStatus).font(.caption)
            HStack {
                Button("Share screen") { ARMSX2Bridge.xxqVideoStart() }.buttonStyle(.borderless)
                Button("Stop video") { ARMSX2Bridge.xxqVideoStop() }.buttonStyle(.borderless)
            }
            HStack {
                Button("Start") { status = ARMSX2Bridge.xxqStart() }.buttonStyle(.borderless)
                Button("Stop", role: .destructive) { ARMSX2Bridge.xxqStop(); status = "Offline" }.buttonStyle(.borderless)
            }
        }
        .onAppear { status = ARMSX2Bridge.xxqStatus() }
        .onReceive(timer) { _ in
            videoStatus = ARMSX2Bridge.xxqVideoStatus()
            let next = ARMSX2Bridge.xxqStatus()
            if next != "Offline" || status.hasPrefix("http://") { status = next }
        }
    }
}
