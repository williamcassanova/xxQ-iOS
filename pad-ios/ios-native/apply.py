#!/usr/bin/env python3
"""Apply xxQ native LAN controller overlay to a separate ARMSX2 source checkout."""
from pathlib import Path
import argparse, shutil, subprocess

p=argparse.ArgumentParser()
p.add_argument("checkout",type=Path)
p.add_argument("--fixtures",action="store_true",help="test using a minimal source tree, not a Git checkout")
args=p.parse_args()
root=args.checkout.resolve()
here=Path(__file__).resolve().parent
ios=root/"platforms/ios"
if not args.fixtures:
    sha=subprocess.check_output(["git","-C",str(root),"rev-parse","HEAD"],text=True).strip()
    if sha!="6dda8839a15d9f827809a21382163b9209b35ddb":
        raise SystemExit("Use the reviewed upstream revision 6dda8839a15d9f827809a21382163b9209b35ddb in a separate clean checkout.")
    if subprocess.check_output(["git","-C",str(root),"status","--porcelain"],text=True).strip():
        raise SystemExit("Checkout must be clean.")
changes={}
def edit(rel,old,new):
    path=ios/rel
    s=changes.get(path,path.read_text())
    if s.count(old)!=1:raise SystemExit("Unexpected source layout: "+rel)
    changes[path]=s.replace(old,new,1)
edit("Runtime/HostImpls.mm",'#include "IOSRuntime.h"','#include "IOSRuntime.h"\n\nvoid XXQPadApplyOnCPUThread();')
edit("Runtime/HostImpls.mm","    }\n    std::string TranslatePluralToString(","        XXQPadApplyOnCPUThread();\n    }\n    std::string TranslatePluralToString(")
header=ios/"Bridge/ARMSX2Bridge.h"
changes[header]=header.read_text()+"""
// xxQ native LAN controller (experimental)
@interface ARMSX2Bridge (XXQPad)
+ (nonnull NSString*)xxqStart NS_SWIFT_NAME(xxqStart());
+ (void)xxqStop NS_SWIFT_NAME(xxqStop());
+ (void)xxqVideoStart NS_SWIFT_NAME(xxqVideoStart());
+ (void)xxqVideoStop NS_SWIFT_NAME(xxqVideoStop());
+ (void)xxqVideoQuality:(NSInteger)width NS_SWIFT_NAME(xxqVideoQuality(_:));
+ (nonnull NSString*)xxqVideoStatus NS_SWIFT_NAME(xxqVideoStatus());
+ (nonnull NSString*)xxqStatus NS_SWIFT_NAME(xxqStatus());
@end
"""
edit("Swift/Controls/GamepadSettingsView.swift",'            "settings.game-controller.local-multiplayer",','            "settings.game-controller.local-multiplayer",\n            "settings.game-controller.xxq-pad",')
edit("Swift/Controls/GamepadSettingsView.swift","            mappingSection\n","            SettingsGroup {\n                XXQPadSettingsView().settingsRow(\"settings.game-controller.xxq-pad\", line: \"Local Wi-Fi controllers\")\n            }\n            mappingSection\n")
edit("CMakeLists.txt",'		"-framework UIKit"','		"-framework UIKit"\n\t\t"-framework ReplayKit"\n\t\t"-framework CoreImage"\n\t\t"-framework CoreMedia"\n\t\t"-framework CoreVideo"\n\t\t"-framework AudioToolbox"')
plist=ios/"Info.plist.in"
s=plist.read_text()
if "NSLocalNetworkUsageDescription" not in s:
    edit("Info.plist.in","<plist version=\"1.0\">\n<dict>","<plist version=\"1.0\">\n<dict>\n    <key>NSLocalNetworkUsageDescription</key>\n    <string>xxQ receives controller input from phones on your local Wi-Fi network.</string>")
for name,rel in [("XXQPadServer.mm","Runtime/XXQPadServer.mm"),("XXQPadState.h","Runtime/XXQPadState.h"),("XXQPadSettingsView.swift","Swift/Controls/XXQPadSettingsView.swift")]:
    dest=ios/rel
    if dest.exists():raise SystemExit("Overlay already present: "+rel)
    changes[dest]=(here/name).read_text()
html=(here.parent/"public/index.html").read_text().replace('<link rel="stylesheet" href="/style.css">','<style>'+ (here.parent/"public/style.css").read_text()+'</style>').replace('<script src="/app.js" defer></script>','')
html=html.replace("PIN dari Termux","PIN dari iPhone").replace("</body>","<script>"+(here/"direct.js").read_text()+"\n"+(here/"layout.js").read_text()+"</script></body>")
if ')XXQWEB"' in html:raise SystemExit("Raw string delimiter conflict")
changes[ios/"Runtime/XXQPadWeb.h"]='#pragma once\nstatic constexpr char kXXQPadHTML[] = R"XXQWEB('+html+')XXQWEB";\n'
for path,content in changes.items():path.write_text(content)
print("Applied native Wi-Fi controller overlay:",len(changes),"files. iOS compilation and device testing still required.")
