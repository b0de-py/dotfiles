#!/bin/bash
# Preto e amarelo B0DE nas telas novas do Omarchy 4.6+ (senha do disco e login)
# e logo B0DE nelas (bode-logo.sh), na tela final do boot e na de
# desligar/reiniciar.
#
# Trocar de tema regrava essas cores e a imagem, que são do root. Para elas
# voltarem sozinhas, sem senha, este script instala um vigia do systemd
# (bode-splash.path) que chama o splash/bode-splash-apply quando elas mudam. As
# cores da tela final são do usuário: quem as mantém é um hook de troca de tema.
#
# Uso:
#   bode-splash.sh            instala ou atualiza se algo estiver diferente (pede sudo)
#   bode-splash.sh --check    só diz se está tudo aplicado (código 0) ou não (1)
#   bode-splash.sh --build D  só gera a imagem do desligamento em D (sem sudo)
#   bode-splash.sh --remove   desfaz tudo e devolve a logo, as cores e o ícone do Omarchy
set -euo pipefail

SCRIPT_DIR=$(dirname "$(realpath "$0")")
SRC=$SCRIPT_DIR/splash
LOGO=${BODE_LOGO:-$SCRIPT_DIR/logo-bode.png}
LIB=/usr/local/lib/bode-splash
UNITS=/etc/systemd/system
COLORS_HOOK=$SRC/bode-theme-colors.hook
COLORS_HOOK_COPY=$HOME/.config/omarchy/hooks/theme-set.d/bode-theme-colors.hook

# shellcheck source=bode-boot-lib.sh
source "$SCRIPT_DIR/bode-boot-lib.sh"

mode=install
outdir=""
case "${1:-}" in
  --check) mode=check ;;
  --build) mode=build; outdir=${2:?uso: --build DIR} ;;
  --remove) mode=remove ;;
  "") ;;
  *) echo "uso: $0 [--check | --build DIR | --remove]" >&2; exit 2 ;;
esac

if [[ $mode == remove ]]; then
  # Primeiro a logo, que vai na imagem de boot. Se ela falhar, o resto segue.
  status=0
  "$SCRIPT_DIR/bode-logo.sh" --remove || status=1
  # Antes de regravar as cores do login, que saem do tema em uso.
  rm -f "$COLORS_HOOK_COPY"
  bash "$COLORS_HOOK" --undo
  for unit in bode-splash.path bode-splash.service; do
    [[ ! -e $UNITS/$unit ]] || sudo systemctl disable --now "$unit"
  done
  sudo rm -f "$UNITS/bode-splash.path" "$UNITS/bode-splash.service" \
    "$LIB/bode-splash-apply" "$LIB/shutdown.png"
  [[ ! -d $LIB ]] || sudo rmdir --ignore-fail-on-non-empty "$LIB"
  sudo systemctl daemon-reload
  if command -v omarchy-theme-set-splash >/dev/null; then
    # Sem a imagem, o Omarchy regrava tudo com as cores do tema atual.
    sudo rm -f /var/lib/omarchy/login/shutdown.png
    omarchy-theme-set-splash
  fi
  if ((status)); then
    echo "Erro: as cores foram desfeitas, mas a logo não (motivo acima)." >&2
    exit 1
  fi
  echo "Removido. As telas voltaram para a logo do Omarchy e as cores do tema atual."
  exit 0
fi

if [[ $mode != build && ! -x /usr/bin/omarchy-theme-set-splash-colors ]]; then
  echo "Aviso: este Omarchy não tem o splash novo (4.6+); pulando as cores dele e a logo do desligamento."
  exit 0
fi

command -v magick >/dev/null || { echo "Erro: precisa do ImageMagick (magick)." >&2; exit 1; }
[[ -f $LOGO ]] || { echo "Erro: logo $LOGO não encontrada." >&2; exit 1; }

work=${outdir:-$(mktemp -d)}
[[ $mode == build ]] || trap 'rm -rf "$work"' EXIT
mkdir -p "$work"

# O desktop e o Plymouth centralizam a imagem no tamanho real, sem suavizar,
# então a logo vai sem redimensionar. Fundo preto opaco e lados pares, para as
# duas telas a desenharem no mesmo pixel.
magick "$LOGO" -background none -trim +repage -resize '640x320>' \
  -background black -gravity center -extent 640x320 -alpha remove -alpha off \
  -define png:exclude-chunk=all "PNG24:$work/shutdown.png"

if [[ $mode == build ]]; then
  echo "Imagem do desligamento gerada em $work/shutdown.png"
  exit 0
fi

# origem, destino, permissão
FILES=(
  "$work/shutdown.png|$LIB/shutdown.png|644"
  "$SRC/bode-splash-apply|$LIB/bode-splash-apply|755"
  "$SRC/bode-splash.service|$UNITS/bode-splash.service|644"
  "$SRC/bode-splash.path|$UNITS/bode-splash.path|644"
)

installed() {
  local entry src dest
  for entry in "${FILES[@]}"; do
    IFS='|' read -r src dest _ <<<"$entry"
    cmp -s "$src" "$dest" || return 1
  done
  systemctl is-enabled --quiet bode-splash.path &&
    systemctl is-enabled --quiet bode-splash.service &&
    systemctl is-active --quiet bode-splash.path
}

applied() { "$LIB/bode-splash-apply" --check; }

# A logo e a tela final só mudam onde o splash do Omarchy é quem faz o boot;
# máquina com Plymouth continua igual. Se falharem, o resto segue.
status=0
if [[ $mode == check ]]; then
  "$SCRIPT_DIR/bode-logo.sh" --check || status=1
  if bode_uses_omarchy_splash && ! cmp -s "$COLORS_HOOK" "$COLORS_HOOK_COPY"; then
    echo "Cores da tela final do boot NÃO aplicadas."
    status=1
  fi
else
  "$SCRIPT_DIR/bode-logo.sh" || status=1
  if bode_uses_omarchy_splash; then
    if ! cmp -s "$COLORS_HOOK" "$COLORS_HOOK_COPY"; then
      omarchy-hook-install theme-set "$COLORS_HOOK" || status=1
    fi
    bash "$COLORS_HOOK" || status=1
  fi
fi

if installed; then
  # Logo depois de um update ou de uma troca de tema o vigia pode estar no meio
  # do serviço; dá um tempo antes de pedir senha à toa.
  for _ in 1 2 3 4 5 6; do
    if applied; then
      echo "Cores B0DE do splash e logo do desligamento já estão aplicadas."
      exit "$status"
    fi
    sleep 1
  done
fi

if [[ $mode == check ]]; then
  echo "Cores B0DE do splash ou logo do desligamento NÃO aplicadas."
  exit 1
fi

if ! installed; then
  echo "Instalando as cores B0DE do splash e a logo do desligamento..."
  sudo install -d -o root -g root -m 755 "$LIB"
  for entry in "${FILES[@]}"; do
    IFS='|' read -r src dest perm <<<"$entry"
    sudo install -o root -g root -m "$perm" "$src" "$dest"
  done
  sudo systemctl daemon-reload
  sudo systemctl enable bode-splash.path bode-splash.service
  sudo systemctl restart bode-splash.path
fi

if sudo systemctl start bode-splash.service && applied; then
  echo "Pronto. Senha do disco e login em preto e amarelo, e a logo B0DE ao desligar."
else
  echo "Erro: as cores ou a logo do splash não foram aplicadas por inteiro." >&2
  echo "Veja: journalctl -b -u bode-splash.service" >&2
  exit 1
fi
exit "$status"
