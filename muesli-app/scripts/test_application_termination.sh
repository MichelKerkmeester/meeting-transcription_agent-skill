#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────
# COMPONENT: TEST APPLICATION TERMINATION
# ───────────────────────────────────────────────────────────────
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
xcrun swiftc -parse-as-library \
  "$root/native/MuesliNative/Sources/MuesliNativeApp/application-termination.swift" \
  "$root/native/MuesliNative/Sources/MuesliNativeApp/shutdown-deadline.swift" \
  "$root/scripts/fixtures/application-termination-probe.swift" \
  -o "$tmp_dir/probe"
if [[ "${1:-}" == "--direct" ]]; then
  "$tmp_dir/probe" --direct
else
  "$tmp_dir/probe"
  "$tmp_dir/probe" --stuck
fi
