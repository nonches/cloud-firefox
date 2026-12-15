#!/usr/bin/env bash
# Runs on every container start: waits for the VNC desktop, then launches Firefox.
LOG=/tmp/start-firefox.log
SELF="$(readlink -f "$0")"

# Detach into our own session so the process isn't killed when the startup command exits.
if [ -z "${FF_DETACHED:-}" ]; then
  FF_DETACHED=1 setsid nohup bash "$SELF" >>"$LOG" 2>&1 </dev/null &
  exit 0
fi

echo "[$(date)] start-firefox: waiting for display"
export DISPLAY=:1
export MOZ_DISABLE_CONTENT_SANDBOX=1

# Wait up to 2 minutes for the X display (desktop-lite starts it asynchronously).
for _ in $(seq 1 60); do
  [ -S /tmp/.X11-unix/X1 ] && break
  sleep 2
done
if [ ! -S /tmp/.X11-unix/X1 ]; then
  echo "[$(date)] ERROR: display :1 never appeared"
  exit 1
fi
sleep 3  # let the window manager finish starting

if pgrep -f '^/opt/firefox/firefox' >/dev/null; then
  echo "[$(date)] Firefox already running."
  exit 0
fi

# Re-run setup if the install is missing (e.g. onCreateCommand failed).
[ -x /opt/firefox/firefox ] || bash "$(dirname "$SELF")/setup.sh"

echo "[$(date)] launching Firefox"
exec /opt/firefox/firefox --no-remote
