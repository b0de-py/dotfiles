#!/bin/bash
# Mostra e esconde um app no estilo do dock do Omarchy 4.6 (workspace
# special:minimized). Uso: toggle-app.sh <classe-da-janela> <comando-para-abrir...>
#   - sem janela: abre o app;
#   - minimizado ou em outro workspace: traz para o workspace atual e foca;
#   - em foco no workspace atual: minimiza de volta para o dock.
# TOGGLE_DRY=1 só imprime a ação, sem mexer em nada.
set -euo pipefail

class=${1:?uso: toggle-app.sh <classe> <comando...>}
shift

dry=${TOGGLE_DRY:-0}
run() { if [[ $dry == 1 ]]; then echo "[dry] $*"; else "$@"; fi; }
dispatch() { if [[ $dry == 1 ]]; then echo "[dry] hyprctl dispatch $1"; else hyprctl dispatch "$1" >/dev/null; fi; }

read -r addr ws_name < <(hyprctl clients -j | jq -r --arg c "$class" \
  'first(.[] | select(.class | test("^" + $c + "$"; "i")) | "\(.address) \(.workspace.name)") // empty') || true

if [[ -z ${addr:-} ]]; then
  if [[ $dry == 1 ]]; then echo "[dry] abrir: $*"; else setsid uwsm-app -- "$@" >/dev/null 2>&1 & fi
  exit 0
fi

read -r active_ws active_addr < <( { hyprctl activeworkspace -j | jq -r '.id'; hyprctl activewindow -j | jq -r '.address // ""'; } | paste -sd' ') || true

if [[ $ws_name != "special:minimized" && $addr == "${active_addr:-}" ]]; then
  run omarchy-hyprland-window-minimize "$addr"
else
  dispatch "hl.dsp.window.move({ workspace = \"$active_ws\", follow = false, window = \"address:$addr\" })"
  dispatch "hl.dsp.focus({ window = \"address:$addr\" })"
fi
