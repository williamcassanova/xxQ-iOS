// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import Combine

struct XXQPadSettingsView: View {
    @State private var status = "Offline"
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("xxQ LAN Controller").font(.headline)
            Text("Connect two phones on your trusted Wi-Fi. Set Multitap to Disabled and disconnect physical controllers from these ports.")
                .font(.caption).foregroundStyle(.secondary)
            Text(status).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
            HStack {
                Button("Start") { status = ARMSX2Bridge.xxqStart() }.buttonStyle(.borderless)
                Button("Stop", role: .destructive) { ARMSX2Bridge.xxqStop(); status = "Offline" }.buttonStyle(.borderless)
            }
        }
        .onAppear { status = ARMSX2Bridge.xxqStatus() }
        .onReceive(timer) { _ in
            let next = ARMSX2Bridge.xxqStatus()
            if next != "Offline" || status.hasPrefix("http://") { status = next }
        }
    }
}
