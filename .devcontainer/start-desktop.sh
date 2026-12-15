#!/usr/bin/env bash
# Runs on every container start: (re)starts the KasmVNC desktop, which launches Firefox.
LOG=/tmp/start-desktop.log
SELF="$(readlink -f "$0")"

# Detach into our own session so we aren't killed when the startup command exits.
if [ -z "${DESKTOP_DETACHED:-}" ]; then
  DESKTOP_DETACHED=1 setsid nohup bash "$SELF" >>"$LOG" 2>&1 </dev/null &
  exit 0
fi

RES="${VNC_RESOLUTION:-1280x720}"
echo "[$(date)] start-desktop: starting"

# Install anything missing (e.g. if onCreateCommand failed part-way).
if ! command -v vncserver >/dev/null 2>&1 || [ ! -x /opt/firefox/firefox ]; then
  echo "[$(date)] components missing, running setup.sh"
  bash "$(dirname "$SELF")/setup.sh" || { echo "[$(date)] ERROR: setup failed"; exit 1; }
fi

# Clean up any stale session so a restart always works.
vncserver -kill :1 >/dev/null 2>&1 || true
rm -f /tmp/.X1-lock /tmp/.X11-unix/X1

# sg picks up the ssl-cert group right after setup without needing a re-login.
CMD="vncserver :1 -geometry ${RES} -depth 24 -disableBasicAuth -websocketPort 6901"
if ! sg ssl-cert -c "$CMD" </dev/null; then
  echo "[$(date)] sg failed, trying without it"
  $CMD </dev/null
fi

# Confirm the web port is listening.
for _ in $(seq 1 30); do
  if ss -ltn 2>/dev/null | grep -q ':6901 '; then
    echo "[$(date)] KasmVNC is up on port 6901"
    exit 0
  fi
  sleep 1
done
echo "[$(date)] ERROR: port 6901 never opened. VNC logs:"
tail -n 40 "$HOME"/.vnc/*.log 2>/dev/null
exit 1
