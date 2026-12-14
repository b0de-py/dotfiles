#!/bin/bash
# Teams e Spotify como "drop-down": cada um mora num workspace especial próprio
# (special:<nome>), em tiling e ocupando a tela toda, e aparece/some por cima do
# workspace atual sem trocar de workspace. A animação (descer de cima e subir de
# volta) é a dos workspaces especiais do Omarchy (specialWorkspaceIn/Out).
#
# Uso: toggle-app.sh <nome-do-especial> <classe-da-janela> <comando-para-abrir...>
#   - sem janela: abre o app já no especial (a window rule do hyprland.lua também
#     manda janelas novas pra lá);
#   - janela fora do especial (minimizada no dock ou num workspace normal): leva
#     pro especial;
#   - depois alterna o especial (mostra ou esconde).
# TOGGLE_DRY=1 só imprime as ações.
set -euo pipefail

name=${1:?uso: toggle-app.sh <especial> <classe> <comando...>}
class=${2:?uso: toggle-app.sh <especial> <classe> <comando...>}
shift 2
special="special:$name"

dry=${TOGGLE_DRY:-0}
dispatch() { if [[ $dry == 1 ]]; then echo "[dry] hyprctl dispatch $1"; else hyprctl dispatch "$1" >/dev/null; fi; }

read -r addr ws_name < <(hyprctl clients -j | jq -r --arg c "$class" \
  'first(.[] | select(.class | test("^" + $c + "$"; "i")) | "\(.address) \(.workspace.name)") // empty') || true

if [[ -z ${addr:-} ]]; then
  if [[ $dry == 1 ]]; then echo "[dry] abrir: $*"; else setsid uwsm-app -- "$@" >/dev/null 2>&1 & fi
  # A window rule põe a janela no especial e o mostra quando ela abrir.
  exit 0
fi

if [[ $ws_name != "$special" ]]; then
  dispatch "hl.dsp.window.move({ workspace = \"$special\", follow = false, window = \"address:$addr\" })"
fi

dispatch "hl.dsp.workspace.toggle_special(\"$name\")"
