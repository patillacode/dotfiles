#!/usr/bin/env bash
# PostToolUse (Edit|Write|MultiEdit): ruff-format and autofix the single .py file just edited.
command -v jq >/dev/null && command -v ruff >/dev/null || exit 0

f=$(jq -r '.tool_input.file_path // empty')
[[ "$f" == *.py && -f "$f" ]] || exit 0

ruff format --quiet "$f" >/dev/null 2>&1
ruff check --fix --quiet "$f" >/dev/null 2>&1
exit 0
