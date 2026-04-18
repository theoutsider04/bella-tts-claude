#!/bin/bash
# Install Bella TTS for Claude Code.
# Usage: bash install-bella.sh <ELEVENLABS_API_KEY>
# Requires: macOS, Claude Code, jq (installs via brew if missing).

set -euo pipefail

API_KEY="${1:-}"
if [ -z "$API_KEY" ]; then
  read -sp "ElevenLabs API key: " API_KEY
  echo
fi
if [ -z "$API_KEY" ]; then
  echo "no key provided, exiting" >&2
  exit 1
fi

if [[ "$OSTYPE" != "darwin"* ]]; then
  echo "this installer is macOS-only (uses Keychain + afplay)" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "installing jq via homebrew..."
  if ! command -v brew >/dev/null 2>&1; then
    echo "install homebrew first: https://brew.sh" >&2
    exit 1
  fi
  brew install jq
fi

security add-generic-password -a "$USER" -s "ELEVENLABS_API_KEY" -w "$API_KEY" -U
echo "✓ key stored in macOS Keychain"

BELLA_ID=$(curl -s -H "xi-api-key: $API_KEY" "https://api.elevenlabs.io/v1/voices" \
  | jq -r '.voices[] | select(.name | test("bella"; "i")) | .voice_id' | head -1)
if [ -z "$BELLA_ID" ]; then
  echo "couldn't find Bella voice on your account, using fallback ID" >&2
  BELLA_ID="hpp4J3VqNfWAUOO0d1Us"
fi
echo "✓ bella voice_id: $BELLA_ID"

mkdir -p "$HOME/.claude/hooks"
cat > "$HOME/.claude/hooks/tts-bella.sh" <<HOOK
#!/bin/bash
# Stop hook → ElevenLabs Bella TTS → afplay
set -euo pipefail

HOOK_JSON=\$(cat)
TEXT=\$(echo "\$HOOK_JSON" | jq -r '.last_assistant_message // empty')
[ -z "\$TEXT" ] && exit 0

CLEAN=\$(echo "\$TEXT" \\
  | perl -0777 -pe 's/\`\`\`.*?\`\`\`//gs' \\
  | sed -E 's/\`[^\`]*\`//g' \\
  | sed -E 's/\|[^|]*\|[^|]*\|[^|]*\|//g' \\
  | sed -E 's/→→/ship to prod/g; s/→/next/g; s/✓/done/g; s/↺/revert/g; s/💤/later/g; s/🔥/critical/g; s/~/vibes/g' \\
  | sed -E 's/[#*_>\`]//g' \\
  | tr -s '[:space:]' ' ' \\
  | cut -c1-600)

[ -z "\${CLEAN// /}" ] && exit 0

API_KEY=\$(security find-generic-password -a "\$USER" -s "ELEVENLABS_API_KEY" -w 2>/dev/null || echo "")
[ -z "\$API_KEY" ] && exit 0

pkill -f "afplay.*tts-bella" 2>/dev/null || true

(
  TMPFILE=\$(mktemp -t tts-bella.XXXXXX).mp3
  BODY=\$(jq -n --arg t "\$CLEAN" '{text: \$t, model_id: "eleven_multilingual_v2", voice_settings: {stability: 0.45, similarity_boost: 0.85, style: 0.3, use_speaker_boost: true}}')
  curl -s -X POST \\
    "https://api.elevenlabs.io/v1/text-to-speech/$BELLA_ID" \\
    -H "xi-api-key: \$API_KEY" \\
    -H "Content-Type: application/json" \\
    -d "\$BODY" \\
    -o "\$TMPFILE"
  if [ -s "\$TMPFILE" ] && file "\$TMPFILE" | grep -qi 'audio\\|mpeg'; then
    afplay "\$TMPFILE" 2>/dev/null
  fi
  rm -f "\$TMPFILE"
) >/dev/null 2>&1 &

exit 0
HOOK
chmod +x "$HOME/.claude/hooks/tts-bella.sh"
echo "✓ hook script written"

SETTINGS="$HOME/.claude/settings.json"
mkdir -p "$HOME/.claude"
[ -f "$SETTINGS" ] || echo '{}' > "$SETTINGS"

jq '.hooks = (.hooks // {}) | .hooks.Stop = ([(.hooks.Stop // [])[] | select(.hooks[0].command // "" | contains("tts-bella") | not)] + [{"hooks":[{"type":"command","command":"~/.claude/hooks/tts-bella.sh"}]}])' \
  "$SETTINGS" > "$SETTINGS.tmp" && mv "$SETTINGS.tmp" "$SETTINGS"
echo "✓ Stop hook registered in $SETTINGS"

echo
echo "testing voice..."
echo '{"last_assistant_message":"Hey. Bella here. Ready when you are.","hook_event_name":"Stop"}' | "$HOME/.claude/hooks/tts-bella.sh"
sleep 5
echo "done. restart Claude Code to activate."
