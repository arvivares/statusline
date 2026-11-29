#!/usr/bin/env bash
# Real XDG Portal selection/cancellation on an isolated Xvfb + D-Bus session.
set -euo pipefail
[[ $# == 1 && $(uname -s) == Linux && $(id -u) != 0 ]] || {
  echo 'Usage: smoke-dialog-linux.sh <dialog-smoke executable>, as a non-root Linux user.' >&2
  exit 2
}
for tool in realpath xvfb-run dbus-run-session dbus-update-activation-environment xdotool openbox scrot; do
  command -v "$tool" >/dev/null || { echo "Missing tool: $tool" >&2; exit 1; }
done
executable=$(realpath -- "$1")
[[ -x $executable ]] || { echo 'Probe executable is missing.' >&2; exit 1; }
evidence=$(mktemp -d "${TMPDIR:-/tmp}/statusline-dialog-smoke.XXXXXX")
mkdir "$evidence/config" "$evidence/data" "$evidence/cache" "$evidence/runtime"
chmod 700 "$evidence/runtime"
printf 'Statusline test fixture\n' > "$evidence/fixture.txt"
env XDG_CURRENT_DESKTOP=GNOME LIBGL_ALWAYS_SOFTWARE=true \
  XDG_CONFIG_HOME="$evidence/config" XDG_DATA_HOME="$evidence/data" \
  XDG_CACHE_HOME="$evidence/cache" XDG_RUNTIME_DIR="$evidence/runtime" \
  xvfb-run -a dbus-run-session -- bash -s -- "$executable" "$evidence" <<'SESSION'
set -euo pipefail
executable=$1
evidence=$2
probe_pid=""
wm_pid=""
cleanup() {
  local probe_exit=$?
  if [[ -n $probe_pid ]]; then
    kill "$probe_pid" 2>/dev/null || true
    wait "$probe_pid" 2>/dev/null || true
  fi
  if [[ -n $wm_pid ]]; then
    kill "$wm_pid" 2>/dev/null || true
    wait "$wm_pid" 2>/dev/null || true
  fi
  if [[ $probe_exit != 0 ]]; then
    echo 'Isolated picker logs (test fixtures only):' >&2
    for log in "$evidence"/*.log; do
      [[ ! -f $log ]] || tail -n 60 "$log" >&2
    done
  fi
  exit "$probe_exit"
}
trap cleanup EXIT
dbus-update-activation-environment DISPLAY XAUTHORITY XDG_CURRENT_DESKTOP XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_RUNTIME_DIR
openbox --sm-disable > "$evidence/window-manager.log" 2>&1 &
wm_pid=$!
sleep 0.5
kill -0 "$wm_pid"
for mode in select cancel; do
  "$executable" "$evidence/$mode.result" "$evidence/fixture.txt" "$mode" > "$evidence/$mode.log" 2>&1 &
  probe_pid=$!
  dialog=""
  for ((attempt = 0; attempt < 100; attempt++)); do
    kill -0 "$probe_pid" 2>/dev/null || { echo 'Probe exited before opening its picker.' >&2; exit 1; }
    dialog=$(xdotool search --onlyvisible --name '^Statusline dialog smoke$' 2>/dev/null | head -n 1) || true
    [[ -z $dialog ]] || break
    sleep 0.2
  done
  [[ -n $dialog ]] || { echo 'Native file picker did not appear.' >&2; exit 1; }
  xdotool windowactivate --sync "$dialog"
  # A mapped top-level window can precede its GTK entry widgets. Use real
  # XTest keyboard input after focus settles, not XSendEvent to the window.
  sleep 0.5
  printf 'Picker mode=%s window=%s active=' "$mode" "$dialog"
  xdotool getactivewindow getwindowname || true
  scrot "$evidence/$mode-before.png"
  if [[ $mode == select ]]; then
    xdotool key --clearmodifiers ctrl+l
    sleep 0.2
    xdotool type --clearmodifiers -- "$evidence/fixture.txt"
    scrot "$evidence/$mode-typed.png"
    xdotool key --clearmodifiers Return
    # Ubuntu 22.04's GTK3 portal leaves a valid location entry open and labels
    # its action "Select". Click that observed bottom-right action rather than
    # assuming an Open mnemonic. Newer portals already accept Return above.
    sleep 0.5
    if [[ ! -f "$evidence/$mode.result" ]] &&
        xdotool search --onlyvisible --name '^Statusline dialog smoke$' 2>/dev/null | grep -qx "$dialog"; then
      xdotool windowactivate --sync "$dialog"
      geometry=$(xdotool getwindowgeometry --shell "$dialog")
      width=$(printf '%s\n' "$geometry" | awk -F= '$1 == "WIDTH" { print $2 }')
      height=$(printf '%s\n' "$geometry" | awk -F= '$1 == "HEIGHT" { print $2 }')
      [[ $width =~ ^[0-9]+$ && $height =~ ^[0-9]+$ && $width -gt 100 && $height -gt 100 ]]
      xdotool mousemove --sync --window "$dialog" "$((width - 48))" "$((height - 24))"
      xdotool click --clearmodifiers 1
    fi
    scrot "$evidence/$mode-after.png"
  else
    xdotool key --clearmodifiers Escape
  fi
  wait "$probe_pid"
  probe_pid=""
  grep -qx passed "$evidence/$mode.result"
  echo "Native XDG Portal file picker: $mode passed."
done
SESSION
printf 'Private picker evidence: %s\n' "$evidence"
