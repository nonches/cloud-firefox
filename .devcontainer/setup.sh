#!/usr/bin/env bash
# One-time setup: installs Firefox into /opt/firefox. Safe to re-run.
set -euo pipefail

if [ -x /opt/firefox/firefox ]; then
  echo "Firefox already installed."
  exit 0
fi

sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  ca-certificates curl xz-utils bzip2 fonts-liberation \
  libdbus-glib-1-2 libgtk-3-0 libasound2 libx11-xcb1 libxt6 libxtst6

# Note: the old config downloaded https://mozilla.org, which is the homepage HTML, not Firefox.
URL='https://download.mozilla.org/?product=firefox-latest&os=linux64&lang=en-US'
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

curl -fL --retry 3 --retry-delay 3 -o "$TMP/firefox.tar" "$URL"

# Guard against getting an HTML page again instead of the real archive (~70 MB+).
if [ "$(stat -c %s "$TMP/firefox.tar")" -lt 10000000 ]; then
  echo "ERROR: downloaded file is too small to be Firefox:" >&2
  head -c 300 "$TMP/firefox.tar" >&2
  exit 1
fi

# Newer Firefox ships .tar.xz, older .tar.bz2. tar auto-detects either.
sudo tar -xf "$TMP/firefox.tar" -C /opt/
sudo ln -sf /opt/firefox/firefox /usr/local/bin/firefox
echo "Firefox installed: $(/opt/firefox/firefox --version)"
