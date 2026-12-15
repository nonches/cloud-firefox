#!/usr/bin/env bash
# One-time setup: installs KasmVNC (remote desktop in the browser) and Firefox.
# Safe to re-run: each step is skipped if it is already done.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

RES="${VNC_RESOLUTION:-1280x720}"
W="${RES%x*}"
H="${RES#*x}"
ARCH="$(dpkg --print-architecture)"

echo "==> Installing base packages"
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  ca-certificates curl jq xz-utils bzip2 \
  openbox wmctrl xterm dbus-x11 \
  fonts-liberation fonts-dejavu-core \
  libdbus-glib-1-2 libgtk-3-0 libasound2 libx11-xcb1 libxt6 libxtst6

echo "==> Installing KasmVNC"
if ! dpkg -s kasmvncserver >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  AUTH=()
  [ -n "${GITHUB_TOKEN:-}" ] && AUTH=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  URL="$(curl -fsSL "${AUTH[@]}" https://api.github.com/repos/kasmtech/KasmVNC/releases/latest \
    | jq -r --arg a "$ARCH" '.assets[].browser_download_url
        | select(test("kasmvncserver_jammy_[0-9.]+_" + $a + "\\.deb$"))' | head -1)"
  if [ -z "$URL" ]; then
    echo "ERROR: could not find a KasmVNC jammy .deb in the latest release." >&2
    echo "Check https://github.com/kasmtech/KasmVNC/releases for the current file names." >&2
    exit 1
  fi
  echo "Downloading $URL"
  curl -fL --retry 3 --retry-delay 3 -o "$TMP/kasmvnc.deb" "$URL"
  sudo apt-get install -y "$TMP/kasmvnc.deb"
fi
sudo adduser "$USER" ssl-cert >/dev/null 2>&1 || true

echo "==> Configuring KasmVNC (${W}x${H}, plain http, resolution locked)"
mkdir -p "$HOME/.vnc"
cat > "$HOME/.vnc/kasmvnc.yaml" <<EOF
network:
  protocol: http
  interface: 0.0.0.0
  websocket_port: 6901
  ssl:
    require_ssl: false
desktop:
  resolution:
    width: ${W}
    height: ${H}
  allow_resize: false
EOF

# Auth is disabled at launch (the Codespaces port is private and needs a GitHub login),
# but vncserver still expects a user to exist, so create one: user "$USER", password "codespace".
printf 'codespace\ncodespace\n' | vncpasswd -u "$USER" -w -r >/dev/null 2>&1 || true

# Skip vncserver's interactive "choose a desktop" prompt and use our own session script.
touch "$HOME/.vnc/.de-was-selected"
cat > "$HOME/.vnc/xstartup" <<'EOF'
#!/bin/sh
# Session script: starts Firefox and a minimal window manager.
export MOZ_DISABLE_CONTENT_SANDBOX=1
unset SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
if command -v dbus-launch >/dev/null 2>&1; then
  eval "$(dbus-launch --sh-syntax)"
fi
/opt/firefox/firefox --no-remote --profile "$HOME/.firefox-profile" >>/tmp/firefox.log 2>&1 &
# Maximize Firefox once its window exists (best effort).
( sleep 6; wmctrl -r Firefox -b add,maximized_vert,maximized_horz ) >/dev/null 2>&1 &
exec openbox
EOF
chmod +x "$HOME/.vnc/xstartup"

echo "==> Installing Firefox"
if [ ! -x /opt/firefox/firefox ]; then
  TMP2="$(mktemp -d)"
  # Note: the original config downloaded https://mozilla.org, which is a web page, not Firefox.
  curl -fL --retry 3 --retry-delay 3 -o "$TMP2/firefox.tar" \
    'https://download.mozilla.org/?product=firefox-latest&os=linux64&lang=en-US'
  # Guard against getting an HTML page instead of the real archive (~70 MB+).
  if [ "$(stat -c %s "$TMP2/firefox.tar")" -lt 10000000 ]; then
    echo "ERROR: downloaded file is too small to be Firefox:" >&2
    head -c 300 "$TMP2/firefox.tar" >&2
    exit 1
  fi
  sudo tar -xf "$TMP2/firefox.tar" -C /opt/   # auto-detects .tar.xz or .tar.bz2
  rm -rf "$TMP2"
fi
sudo ln -sf /opt/firefox/firefox /usr/local/bin/firefox

# Firefox settings that make it feel smoother over a remote desktop.
mkdir -p "$HOME/.firefox-profile"
cat > "$HOME/.firefox-profile/user.js" <<'EOF'
user_pref("general.smoothScroll", false);
user_pref("ui.prefersReducedMotion", 1);
user_pref("toolkit.cosmeticAnimations.enabled", false);
user_pref("browser.tabs.animate", false);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
EOF

echo "Done: $(/opt/firefox/firefox --version)"
