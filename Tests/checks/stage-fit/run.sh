#!/bin/bash
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../common.sh"
swiftc -parse-as-library Sources/StreamProtocol/*.swift Sources/SillHost/CaptureScale.swift \
    Sources/SillHost/StageFit.swift "$here/main.swift" -o "$out/check"
"$out/check"
