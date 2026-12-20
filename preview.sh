#!/usr/bin/env bash
set -euo pipefail

PORT="${1:-4000}"

if command -v bundle >/dev/null 2>&1 && bundle check >/dev/null 2>&1; then
  echo "Starting Jekyll dev server on http://127.0.0.1:${PORT}/ ..."
  exec bundle exec jekyll serve --livereload --host 127.0.0.1 --port "${PORT}"
else
  echo "Jekyll gems not installed locally; using zero-dependency macOS Ruby preview server..."
  exec ruby scripts/local_preview.rb --port "${PORT}"
fi
