#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 Scripts/dictionary.py
swift build -c release --product TapGloss
bin="$(swift build -c release --show-bin-path)"
app="$PWD/dist/TapGloss.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Assets/Info.plist "$app/Contents/"
cp "$bin/TapGloss" "$app/Contents/MacOS/"
cp Assets/AppIcon.icns ThirdParty/ECDICT-LICENSE.txt .build/dictionary/gloss.sqlite3 "$app/Contents/Resources/"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose "$app"
ditto -c -k --norsrc --keepParent "$app" "$PWD/dist/TapGloss.zip"
echo "Built $app"
