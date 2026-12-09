# Selection Translator for macOS

Translate selected or copied text into English or Vietnamese from macOS Services or an
MCP-compatible terminal AI CLI. The translation uses Apple's on-device Translation framework;
the MCP server does not send text to a third-party translation service.

The installer supports **GitHub Copilot CLI** and **Claude Code**. Other clients can use the
same local MCP server if they support the MCP stdio transport.

## Requirements

- macOS 26 or later for the MCP server and CLI integrations.
- macOS 15 or later for the standalone Services app.
- Xcode Command Line Tools with Swift 6 or later (`xcode-select --install`).
- Copilot CLI, Claude Code, or another MCP stdio-compatible client.
- Apple Translation language models installed for the source and target languages.

## Install on a new Mac

1. Copy or download this entire folder onto the Mac.
2. Install Xcode Command Line Tools if they are not already installed:

   ```sh
   xcode-select --install
   swift --version
   ```

3. Open Terminal, change to this folder, and install the CLI integrations:

   ```sh
   cd "/path/to/Terminal translation"
   sh install-cli-integrations.sh
   ```

   The installer builds the MCP server, installs it at
   `~/.local/bin/selection-translator-mcp`, and registers it at user scope for each
   supported CLI found on `PATH`. It also installs the `/translate-selection` skill for
   Copilot CLI and Claude Code. The older `install-copilot-mcp.sh` filename remains as an
   alias for this installer.

4. Start a **new** Copilot or Claude Code session. Check the MCP server and skill:

   ```sh
   copilot mcp list
   copilot skill list
   claude mcp list
   ```

   Run only the commands for the CLI you installed. The first release build may take a few
   minutes while Swift downloads the MCP SDK dependencies.

5. Install Apple's language models before using the headless MCP server. The Services app
   can present Apple's language-download prompts; install it with:

   ```sh
   sh install.sh
   ```

   Then use the app's Services once and accept any language-model download prompts. The
   Services app supports macOS 15+, but the MCP translation API requires macOS 26+.

## Translate in a CLI

1. Highlight the text in the terminal. If your terminal does not copy selected text
   automatically, copy the selection with its normal copy shortcut.
2. Run `/translate-selection` for Vietnamese, or `/translate-selection en` for English.

The skill calls the shared `translate_clipboard` MCP tool, so you do not need to paste the
selected text into a prompt. You can also ask either CLI to translate typed text through the
`translate_text` MCP tool.

Highlighting alone does not trigger a translation: terminal/CLI clients do not expose a
shared selection event for automatically invoking an MCP tool. Use the slash skill or the
optional hotkey below after selecting text.

## Optional short hotkey on macOS

Hammerspoon can type the skill command when Terminal or iTerm2 is focused. Install it with
Homebrew:

```sh
brew install --cask hammerspoon
```

Create `~/.hammerspoon/init.lua` with:

```lua
local terminalBundleIDs = {
  ["com.apple.Terminal"] = true,
  ["com.googlecode.iterm2"] = true,
}

local translateHotkey

local function updateTranslateHotkey()
  local app = hs.application.frontmostApplication()
  local bundleID = app and app:bundleID()
  local isTerminal = bundleID and terminalBundleIDs[bundleID] == true or false

  if isTerminal and not translateHotkey then
    translateHotkey = hs.hotkey.bind({ "alt" }, "z", function()
      hs.eventtap.keyStrokes("/translate-selection")
      hs.eventtap.keyStroke({}, "return")
    end)
  elseif not isTerminal and translateHotkey then
    translateHotkey:delete()
    translateHotkey = nil
  end
end

local appWatcher = hs.application.watcher.new(function(_, eventType)
  if eventType == hs.application.watcher.activated then
    hs.timer.doAfter(0, updateTranslateHotkey)
  end
end)

appWatcher:start()
updateTranslateHotkey()
```

Open Hammerspoon and grant it **System Settings → Privacy & Security → Accessibility**
permission so it can type into the terminal. Keep Hammerspoon running. Highlight/copy the
text, then press **Option+Z**. This types the slash skill into the focused Terminal or iTerm2
session; it does not bypass the AI CLI's own MCP tool-approval settings.

## Stop approval prompts for the clipboard tool

Each CLI has its own permission settings. These optional per-user rules approve only
`translate_clipboard`; they do not approve other tools.

For Copilot CLI in Zsh, add this function to `~/.zshrc`:

```sh
copilot() {
  command copilot --allow-tool='selection-translator(translate_clipboard)' "$@"
}
```

Start a new Terminal window after saving. This pre-approves the clipboard tool on Copilot
launches from Zsh.

For Claude Code, merge this rule into `~/.claude/settings.json`:

```json
{
  "permissions": {
    "allow": [
      "mcp__selection-translator__translate_clipboard"
    ]
  }
}
```

If that file already has settings, add the rule to its existing `permissions.allow` array
instead of replacing the file.

## Use in Terminal Services

Install the app and then:

1. Select text in Terminal.
2. Control-click and choose **Services → Translate Selection to English** or
   **Translate Selection to Vietnamese**.
3. Choose **Copy Translation** in the result dialog to copy the translated text.

If the action is missing, enable it under **System Settings → Keyboard → Keyboard
Shortcuts → Services**. The selection is not replaced.

## Other MCP-compatible CLIs

For a client with MCP stdio support, register this server using the executable path
`~/.local/bin/selection-translator-mcp` and no arguments. Expose both tools:

- `translate_clipboard`, with optional `target_language` (`vi` by default, or `en`).
- `translate_text`, with required `text` and optional `target_language`.

The installed skill is client-specific, so other clients may need their own prompt/skill
that calls `translate_clipboard`. The clipboard must contain the selected text, and the
client must allow local MCP stdio servers.

## Troubleshooting

- **MCP tools are missing:** start a new CLI session and check its MCP server list.
- **The clipboard is empty:** select and copy text first; selection-to-clipboard behavior
  depends on the terminal and CLI.
- **Translation model is unavailable:** install the Apple language model for the detected
  source language and the selected target. The MCP server requires macOS 26+.
- **Claude Code reports a conflicting server:** inspect `claude mcp list` and remove or
  rename the conflicting `selection-translator` entry before rerunning the installer.
