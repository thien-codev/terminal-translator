#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BUILD_DIR=$(mktemp -d "${TMPDIR:-/tmp}/selection-translator-mcp.XXXXXX")
INSTALL_DIR="${HOME}/.local/bin"
SERVER_PATH="${INSTALL_DIR}/selection-translator-mcp"
COPILOT=$(command -v copilot || true)
CLAUDE=$(command -v claude || true)

if [ -z "$COPILOT" ] && [ -z "$CLAUDE" ]; then
    printf 'Install Copilot CLI or Claude Code first; no supported CLI was found on PATH.\n' >&2
    exit 1
fi

cleanup() {
    rm -rf "$BUILD_DIR"
}
trap cleanup EXIT

build_package() {
    GIT_CONFIG_COUNT=1 \
    GIT_CONFIG_KEY_0=safe.bareRepository \
    GIT_CONFIG_VALUE_0=all \
        swift build "$@"
}

build_package \
    --package-path "$SCRIPT_DIR" \
    --configuration release \
    --scratch-path "$BUILD_DIR" \
    --product SelectionTranslatorMCP

BIN_PATH=$(build_package \
    --package-path "$SCRIPT_DIR" \
    --configuration release \
    --scratch-path "$BUILD_DIR" \
    --show-bin-path)

mkdir -p "$INSTALL_DIR"
install -m 755 "$BIN_PATH/SelectionTranslatorMCP" "$SERVER_PATH"

if [ -n "$COPILOT" ]; then
    if copilot mcp get selection-translator >/dev/null 2>&1; then
        copilot mcp remove selection-translator
    fi

    copilot mcp add selection-translator -- "$SERVER_PATH"
    copilot skill add "$SCRIPT_DIR/skills/translate-selection/SKILL.md"
    copilot mcp list
    copilot skill list
fi

if [ -n "$CLAUDE" ]; then
    if claude mcp get selection-translator >/dev/null 2>&1; then
        if ! claude mcp remove selection-translator --scope user; then
            printf 'Could not replace the user-scope selection-translator server. Review `claude mcp list` and remove any conflicting server before retrying.\n' >&2
            exit 1
        fi
    fi

    claude mcp add --scope user --transport stdio selection-translator -- "$SERVER_PATH"
    SKILL_DIR="${HOME}/.claude/skills/translate-selection"
    mkdir -p "$SKILL_DIR"
    install -m 644 "$SCRIPT_DIR/skills/translate-selection/SKILL.md" "$SKILL_DIR/SKILL.md"
    claude mcp list
    printf 'Installed Claude Code skill at %s/SKILL.md\n' "$SKILL_DIR"
fi

printf 'Installed MCP server at %s\n' "$SERVER_PATH"
