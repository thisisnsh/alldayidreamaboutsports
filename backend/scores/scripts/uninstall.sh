#!/bin/bash
# Stop the agent. Saved scores in data/ are left alone.
set -euo pipefail
LABEL="com.thisisnsh.sports-scores"
launchctl bootout "gui/$UID/$LABEL" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
echo "Removed."
