#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BUILD_DIR=$(mktemp -d "${TMPDIR:-/tmp}/selection-translator.XXXXXX")
APP_DIR="${HOME}/Applications/Selection Translator.app"

cleanup() {
    rm -rf "$BUILD_DIR"
}
trap cleanup EXIT

swift build \
    --package-path "$SCRIPT_DIR" \
    --configuration release \
    --scratch-path "$BUILD_DIR"

BIN_PATH=$(swift build \
    --package-path "$SCRIPT_DIR" \
    --configuration release \
    --scratch-path "$BUILD_DIR" \
    --show-bin-path)

mkdir -p "$BUILD_DIR/app/Contents/MacOS" "$HOME/Applications"
cp "$BIN_PATH/SelectionTranslator" "$BUILD_DIR/app/Contents/MacOS/SelectionTranslator"
cp "$SCRIPT_DIR/Info.plist" "$BUILD_DIR/app/Contents/Info.plist"
ditto "$BUILD_DIR/app" "$APP_DIR"

open -gj "$APP_DIR"
printf 'Installed Selection Translator at %s\n' "$APP_DIR"
