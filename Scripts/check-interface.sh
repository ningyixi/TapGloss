#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build --target GlossCore
bin="$(swift build --show-bin-path)"
app="$PWD/.build/Checks.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Assets/Info.plist "$app/Contents/"
plutil -replace CFBundleIdentifier -string io.github.ningyixi.TapGloss.tests "$app/Contents/Info.plist"
cp Assets/AppIcon.icns .build/dictionary/gloss.sqlite3 "$app/Contents/Resources/"
swiftc -parse-as-library -I "$bin/Modules" "$bin"/GlossCore.build/*.swift.o \
    Sources/TapGloss/{AppDelegate,Paragraph,Shortcut,Preferences,SettingsView,LookupController,SelectionReader,VisualReader,DefinitionPanel}.swift \
    Tests/InterfaceChecks.swift -o "$app/Contents/MacOS/TapGloss"
codesign --force --sign - "$app"
"$app/Contents/MacOS/TapGloss"
