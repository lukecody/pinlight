#!/usr/bin/env bash
# Show public GitHub totals only. Never contact a running copy of Pinlight.
set -euo pipefail
repo="${GITHUB_REPOSITORY:-lukecody/pinlight}"
stars=$(gh api "repos/$repo" --jq '.stargazers_count')
gh api --paginate "repos/$repo/releases?per_page=100" |
  jq -sr --arg stars "$stars" '
    [ .[][] | select(.draft == false) | .tag_name as $tag |
      .assets[] | select(.name | endswith(".dmg")) |
      {tag:$tag, count:.download_count} ] as $images |
    "## Pinlight · \(now | strftime("%Y-%m-%d UTC"))",
    "",
    "**\($stars) stars** · **\(($images | map(.count) | add) // 0) disk image downloads** across published releases.",
    "",
    "Release | DMG downloads", "--- | ---",
    ($images[] | "\(.tag | gsub("[^a-zA-Z0-9._-]"; "")) | \(.count)"),
    "",
    "Cumulative GitHub counts include repeat downloads, earlier names and automated requests. They do not measure installs or active users."
  '
