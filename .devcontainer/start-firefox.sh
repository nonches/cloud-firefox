#!/usr/bin/env bash
# Runs on every container start: waits for the VNC desktop, then launches Firefox.
export DISPLAY=:1
export MOZ_DISABLE_CONTENT_SANDBOX=1

# Wait up to 2 minutes for the X display (desktop-lite starts it asynchronously).
for _ in $(seq 1 60); do
  [ -S /tmp/.X11-unix/X1 ] && break
  sleep 2
done

if pgrep -x firefox >/dev/null; then
  echo "Firefox already running."
  exit 0
fi

# Re-run setup if the install is missing (e.g. onCreateCommand failed).
[ -x /opt/firefox/firefox ] || bash "$(dirname "$0")/setup.sh"

exec /opt/firefox/firefox --no-remote
