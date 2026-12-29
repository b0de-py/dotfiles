#!/bin/bash
# Tema B0DE do Plymouth (tela de senha do disco + barra de carregamento) para o
# Omarchy 4.6+, que removeu o omarchy-plymouth-set. As imagens são geradas com o
# ImageMagick: fundo preto, logo B0DE, texto/cadeado/bolinhas em amarelo e a
# barra com trilha cinza escuro e preenchimento amarelo.
#
# Uso:
#   bode-plymouth.sh            gera e instala se algo estiver diferente (pede sudo)
#   bode-plymouth.sh --check    só diz se está tudo aplicado (código 0) ou não (1)
#   bode-plymouth.sh --build D  só gera as imagens em D (sem sudo, para pré-visualizar)
set -euo pipefail

SCRIPT_DIR=$(dirname "$(realpath "$0")")
LOGO=${BODE_LOGO:-$SCRIPT_DIR/logo-bode.png}
THEME=${BODE_PLYMOUTH_THEME:-/usr/share/plymouth/themes/omarchy}

FG=ffcc00      # amarelo B0DE
BG=000000      # fundo preto
TRACK=303030   # trilha da barra (cinza escuro)

mode=install
outdir=""
case "${1:-}" in
  --check) mode=check ;;
  --build) mode=build; outdir=${2:?uso: --build DIR} ;;
  "") ;;
  *) echo "uso: $0 [--check | --build DIR]" >&2; exit 2 ;;
esac

command -v magick >/dev/null || { echo "Erro: precisa do ImageMagick (magick)." >&2; exit 1; }
[[ -f $LOGO ]] || { echo "Erro: logo $LOGO não encontrada." >&2; exit 1; }
[[ -d $THEME ]] || { echo "Erro: tema $THEME não encontrado." >&2; exit 1; }

work=${outdir:-$(mktemp -d)}
[[ $mode == build ]] || trap 'rm -rf "$work"' EXIT
mkdir -p "$work"

PNG=(-define png:exclude-chunk=all)

# Recolore uma imagem do tema para o amarelo (a luminância vira intensidade, com
# ganho 2 e corte em 1: rodar de novo sobre a própria saída dá o mesmo resultado).
tint() {
  magick "$1" -color-matrix '3x3: 0.598 1.174 0.228  0.598 1.174 0.228  0.598 1.174 0.228' -clamp -color-matrix '3x3: 1 0 0  0 0.8 0  0 0 0' "${PNG[@]}" "$2"
}

# O Plymouth do Omarchy desenha a logo em 800 px de largura.
magick "$LOGO" -background none -trim +repage -resize 800x300 "${PNG[@]}" "$work/logo.png"
magick -size 300x10 "xc:#$FG" "${PNG[@]}" "$work/progress_bar.png"
magick -size 300x10 "xc:#$TRACK" "${PNG[@]}" "$work/progress_box.png"
for f in bullet entry lock; do tint "$THEME/$f.png" "$work/$f.png"; done
# Tamanhos originais ficam como estavam; o tint não mexe neles.
# (entry.png tem o contorno do campo de senha; lock.png o cadeado.)

# Arquivos de texto: fundo preto no script e no console do Plymouth.
sed -E 's/^Window\.Set(Background(Top|Bottom)Color)\(0\.101, 0\.105, 0\.149\);/Window.Set\1(0, 0, 0);/' \
  "$THEME/omarchy.script" >"$work/omarchy.script"
sed -E 's/^ConsoleLogBackgroundColor=.*/ConsoleLogBackgroundColor=0x000000/' \
  "$THEME/omarchy.plymouth" >"$work/omarchy.plymouth"

FILES=(logo.png progress_bar.png progress_box.png bullet.png entry.png lock.png omarchy.script omarchy.plymouth)

diffs=()
for f in "${FILES[@]}"; do
  cmp -s "$work/$f" "$THEME/$f" || diffs+=("$f")
done

if [[ $mode == build ]]; then
  echo "Imagens geradas em $work (diferentes do instalado: ${diffs[*]:-nenhuma})"
  exit 0
fi

if ((${#diffs[@]} == 0)); then
  echo "Tema B0DE do Plymouth já está aplicado."
  exit 0
fi

if [[ $mode == check ]]; then
  echo "Tema B0DE do Plymouth NÃO aplicado (diferem: ${diffs[*]})."
  exit 1
fi

echo "Instalando tema B0DE no Plymouth (diferem: ${diffs[*]})..."
for f in "${diffs[@]}"; do
  sudo install -m 644 "$work/$f" "$THEME/$f"
done

echo "Atualizando as imagens de boot (initramfs)..."
if command -v limine-mkinitcpio >/dev/null; then
  sudo limine-mkinitcpio
else
  sudo mkinitcpio -P
fi
echo "Pronto. A barra e a tela de senha mudam no próximo boot."
