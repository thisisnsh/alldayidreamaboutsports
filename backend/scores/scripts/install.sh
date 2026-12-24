#!/bin/bash
# Run the collector as a launchd agent: starts at login, restarts if it dies.
# DRY_RUN=1 prints the service file without touching anything.
# Settings come from .env (see .env.example). Run this again after changing one.
set -euo pipefail

LABEL="com.thisisnsh.sports-scores"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="$HOME/Library/LaunchAgents/$LABEL.plist"
PLIST="$(mktemp)"
trap 'rm -f "$PLIST"' EXIT
LOG="$HOME/Library/Logs/sports-scores.log"

NODE="$(command -v node || true)"
[[ -n "$NODE" ]] || { echo "Node 24 or newer is required: brew install node" >&2; exit 1; }
[[ "$("$NODE" -p 'process.versions.node.split(".")[0]')" -ge 24 ]] || { echo "Node 24 or newer is required, found $("$NODE" -v)" >&2; exit 1; }

[[ -f "$ROOT/.env" ]] || { echo "No .env here. Copy .env.example to .env and fill it in." >&2; exit 1; }
missing="$("$NODE" --env-file="$ROOT/.env" -p '["SOURCE_API", "SOURCE_API_2", "SOURCE_IMAGES", "HEARTBEAT_URL", "SCORES_ENDPOINT", "SCORES_BUCKET", "SCORES_ACCESS_KEY_ID", "SCORES_SECRET_ACCESS_KEY"].filter((n) => !process.env[n]).join(" ")')"
[[ -z "$missing" ]] || { echo "Fill these in in .env first: $missing" >&2; exit 1; }

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
plutil -create xml1 "$PLIST"
plutil -insert Label -string "$LABEL" "$PLIST"
plutil -insert ProgramArguments -array "$PLIST"
i=0
# caffeinate keeps the Mac awake for as long as the collector runs.
for arg in /usr/bin/caffeinate -is "$NODE" "--env-file=$ROOT/.env" "$ROOT/src/index.ts"; do
  plutil -insert "ProgramArguments.$i" -string "$arg" "$PLIST"; i=$((i + 1))
done
plutil -insert WorkingDirectory -string "$ROOT" "$PLIST"
plutil -insert RunAtLoad -bool true "$PLIST"
plutil -insert KeepAlive -bool true "$PLIST"
plutil -insert ThrottleInterval -integer 30 "$PLIST"
plutil -insert StandardOutPath -string "$LOG" "$PLIST"
plutil -insert StandardErrorPath -string "$LOG" "$PLIST"
plutil -lint "$PLIST" >/dev/null

[[ -z "${DRY_RUN:-}" ]] || { cat "$PLIST"; exit 0; }
install -m 600 "$PLIST" "$TARGET"
launchctl bootout "gui/$UID/$LABEL" 2>/dev/null || true
# bootout returns before the old copy has gone, and bootstrap fails until it has.
for _ in 1 2 3 4 5; do
  launchctl bootstrap "gui/$UID" "$TARGET" 2>/dev/null && break
  sleep 1
done
launchctl print "gui/$UID/$LABEL" >/dev/null || { echo "Could not start. Try again, or see $LOG" >&2; exit 1; }
echo "Running. Check: curl localhost:8787/health    Log: $LOG"
