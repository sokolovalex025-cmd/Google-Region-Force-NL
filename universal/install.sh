#!/usr/bin/env bash
# Install and run Google Region Force PRO v4.0.
set -Eeuo pipefail
RAW="https://raw.githubusercontent.com/sokolovalex025-cmd/Google-Region-Force-NL/main/universal"
DEST="/usr/local/sbin/google-region-force-pro"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
[[ $EUID -eq 0 ]] || { echo "Run with sudo." >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "curl is required." >&2; exit 1; }
echo "[1/3] Downloading main script..."
curl -fLsS --retry 3 --connect-timeout 10 "$RAW/google-region-force-pro.sh" -o "$TMP"
echo "[2/3] Checking Bash syntax..."
bash -n "$TMP"
echo "[3/3] Installing dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y --no-install-recommends curl ca-certificates jq locales tzdata
install -m 0755 "$TMP" "$DEST"
echo "Installed: $DEST"
echo "Running Google Region Force PRO v4.0..."
GRF_SKIP_DEPS=1 bash "$DEST" "$@"
