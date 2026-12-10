#!/bin/bash
set -euo pipefail
repo=mrbubzie/Asahi-LTS
mkdir -p lts
run=$(gh api "repos/$repo/actions/workflows/build-debian.yml/runs?status=success&per_page=1" --jq '.workflow_runs[0].id')
[[ $run =~ ^[0-9]+$ ]]
gh run download "$run" -R "$repo" -n asahi-lts-debian-13-arm64 -D lts
(cd lts; sha256sum -c SHA256SUMS)
printf '%s\n' "$run" > lts-run.txt
