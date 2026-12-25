#!/bin/sh
# Create the standalone, locally signed universal app for macOS.
set -eu
cd "$(dirname "$0")/.."
engine=${GODOT:-godot}
if [ "$(uname -s)" != Darwin ]; then
    echo 'Build and sign this release on macOS.' >&2
    exit 1
fi
mkdir -p build/home build/delivery
if [ -f "build/home/Library/Application Support/Godot/export_templates/4.8.stable/macos.zip" ]; then
    export HOME="$PWD/build/home"
fi

name='Canopy Adventure'
app="$PWD/build/delivery/$name.app"
archive="$PWD/build/delivery/Canopy-Adventure-macOS.zip"
"$engine" --headless --path game --log-file "$PWD/build/notices.log" --script ../tools/notices.gd
if ! "$engine" --headless --path game --log-file "$PWD/build/export.log" \
        --export-release macOS "$app" > build/export-output.log 2>&1 ||
        grep -Eq 'ERROR:|SCRIPT ERROR' build/export-output.log; then
    tail -35 build/export-output.log >&2
    exit 1
fi
test -s build/Notices.txt
test -x "$app/Contents/MacOS/$name"
cp build/Notices.txt "$app/Contents/Resources/Notices.txt"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict "$app"
lipo "$app/Contents/MacOS/$name" -verify_arch arm64 x86_64
ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
unzip -tq "$archive"
printf 'Local release at %s\n' "$archive"
