#!/usr/bin/env bash
# Tells a CI workflow whether to skip the jobs that Markdown cannot break, see "CI" in CONTRIBUTING.md.
set -euo pipefail

markdown_only=false
# A stacked pull request never skips: GitHub keeps its checks when its base changes to main later.
if [[ $GITHUB_EVENT_NAME == pull_request && $GITHUB_BASE_REF == main ]]; then
  # HEAD is GitHub's merge of the pull request, and its first parent is main.
  # The assignment stops the script if git fails; an empty output would count as Markdown only.
  other_files=$(git diff --name-only HEAD^1 HEAD -- . ':!*.md')
  if [[ -z $other_files ]]; then
    markdown_only=true
  fi
fi
echo "markdown_only=$markdown_only" >>"$GITHUB_OUTPUT"
