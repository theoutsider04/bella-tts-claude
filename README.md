# bella-tts-claude

Sultry voice narration for [Claude Code](https://claude.com/claude-code). Every time Claude finishes a reply, Bella from ElevenLabs reads it aloud.

## Install (macOS)

1. Sign up at [elevenlabs.io](https://elevenlabs.io) and grab an API key from **Profile → API Keys**.
2. Run:

```bash
curl -sSL https://raw.githubusercontent.com/theoutsider04/bella-tts-claude/main/install.sh | bash -s -- YOUR_ELEVENLABS_KEY
```

Or download `install.sh` and run `bash install.sh` — it prompts for the key.

3. Restart Claude Code.

## What it does

- Stores API key in macOS Keychain (not a dotfile)
- Auto-detects Bella's voice ID from your account
- Installs `jq` via Homebrew if missing
- Adds a `Stop` hook to `~/.claude/settings.json` pointing at `~/.claude/hooks/tts-bella.sh`
- Strips code fences, tables, and markdown so Bella only reads prose
- Kills any in-flight Bella before starting a new one (no overlap)

## Requirements

- macOS (uses `security` + `afplay`)
- Claude Code installed
- Homebrew (for `jq`, if not already installed)

## Swap the voice

Edit `~/.claude/hooks/tts-bella.sh` and replace the voice ID in the curl URL with any voice ID from `GET /v1/voices` on the ElevenLabs API.

## Uninstall

```bash
rm ~/.claude/hooks/tts-bella.sh
security delete-generic-password -a "$USER" -s "ELEVENLABS_API_KEY"
# Then remove the Stop entry from ~/.claude/settings.json
```
