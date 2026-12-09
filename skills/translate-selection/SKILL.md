---
name: translate-selection
description: Translate text highlighted or copied in a terminal-based AI CLI using the selection-translator clipboard tool. Use when the user invokes /translate-selection.
---

Translate the text currently highlighted or copied to the macOS clipboard in the current CLI.

Call the `translate_clipboard` tool from the `selection-translator` MCP server. Use `vi` as
the target language by default. If `$ARGUMENTS` is `en`, translate to English; if it is `vi`,
translate to Vietnamese. Do not ask the user to paste or retype the selected text. Return the
translation from the tool without adding commentary. If the clipboard is empty, explain that
the user should highlight the text first.
