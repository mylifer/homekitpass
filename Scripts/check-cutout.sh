#!/bin/bash
# Tries the background removal on a real product picture. Vision may be missing on virtual Macs, so this only reports.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-$(mktemp -d)}
mkdir -p "$out"
cp Tests/cutout.swift "$out/main.swift" # Top-level code needs this name.
MACOSX_DEPLOYMENT_TARGET=15.0 xcrun swiftc HomePass/Services/Cutout.swift "$out/main.swift" -o "$out/tool"
curl -fsSL -m 30 -o "$out/in.jpg" "https://www.ikea.com/de/en/images/products/klippbok-water-leakage-sensor-smart__1420217_pe977208_s5.jpg" || { echo "CUTOUT no picture"; exit 0; }
"$out/tool" "$out/in.jpg" "$out/out.png"
rm -f "$out/tool" "$out/main.swift"
