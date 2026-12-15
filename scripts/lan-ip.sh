#!/usr/bin/env bash
set -Eeuo pipefail

command -v ip >/dev/null 2>&1 || exit 0
candidates="$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for (i=1; i<=NF; i++) if ($i == "src") {print $(i+1); exit}}' || true)"
if [ -z "$candidates" ]; then
  candidates="$(ip -o -4 addr show scope global 2>/dev/null | awk '{split($4, a, "/"); print a[1]}' || true)"
fi
while IFS= read -r address; do
  [ -n "$address" ] || continue
  if python3 - "$address" <<'PY' >/dev/null 2>&1
import ipaddress
import sys
try:
    raise SystemExit(0 if ipaddress.ip_address(sys.argv[1]).is_private else 1)
except ValueError:
    raise SystemExit(1)
PY
  then
    printf '%s\n' "$address"
    exit 0
  fi
done <<<"$candidates"
