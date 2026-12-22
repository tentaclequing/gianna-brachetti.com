#!/bin/bash
# Refresh the website's copy of the learning objectives builder.
# Copies files only. Does not commit or publish.
set -euo pipefail
SITE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP="${1:-$HOME/work/learning-objectives-builder}"
node --test "$APP/tests/" > /dev/null || { echo "The app's tests fail. Nothing was copied."; exit 1; }
[ -z "$(git -C "$APP" status --porcelain)" ] || echo "Note: the app has changes that are not committed yet."
node "$APP/scripts/copy-app.js" "$SITE/static/tools/learning-objectives"
echo "Preview: hugo server -D, then open http://localhost:1313/tools/"
