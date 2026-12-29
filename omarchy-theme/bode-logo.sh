#!/bin/bash
# Logo B0DE no lugar do nome Omarchy na senha do disco, no login e na tela
# final do boot (Omarchy 4.6+ com o splash próprio). As três telas usam o mesmo
# arquivo do pacote omarchy-settings, o Logo.qml, e a primeira vai dentro da
# imagem de boot. O bode-splash.sh chama este script; não é preciso rodar à mão.
#
# Só troca se o arquivo instalado for um original conhecido e quem o usa
# continuar usando do mesmo jeito. Se não for, avisa e deixa o do Omarchy: é a
# tela que pede a senha do disco.
#
# Uso:
#   bode-logo.sh               instala se estiver diferente e refaz as imagens de boot (pede sudo)
#   bode-logo.sh --files-only  igual, sem refazer as imagens (quem chama refaz depois)
#   bode-logo.sh --check       só diz se está tudo aplicado (código 0) ou não (1)
#   bode-logo.sh --remove      devolve o original e refaz as imagens de boot
set -euo pipefail

SCRIPT_DIR=$(dirname "$(realpath "$0")")
SRC=$SCRIPT_DIR/splash/Logo.qml
OMARCHY=/usr/share/omarchy
UI=$OMARCHY/default/splash/ui
TARGET=$UI/Logo.qml
COVER=$OMARCHY/shell/startup-cover.qml
ORIGINAL=/usr/local/lib/bode-splash/Logo.qml.omarchy
# O que o Omarchy anota depois de refazer as imagens de boot.
BUILT=/var/lib/omarchy/initcpio.sha256

# Originais já testados com a logo B0DE (sha256). Quando o Omarchy mudar o
# Logo.qml, confira se a interface é a mesma e acrescente o novo aqui.
KNOWN=(
  7b3ff249b9742fa39a4ba286e19acaf524efa64af420d437ba7ac9bb6054e4f7 # 4.6.3
)

# shellcheck source=bode-boot-lib.sh
source "$SCRIPT_DIR/bode-boot-lib.sh"

mode=install
case "${1:-}" in
  --files-only) mode=files ;;
  --check) mode=check ;;
  --remove) mode=remove ;;
  "") ;;
  *) echo "uso: $0 [--files-only | --check | --remove]" >&2; exit 2 ;;
esac

is_ours() { grep -q '^// B0DE-LOGO:' "$1" 2>/dev/null; }

is_known_original() {
  local sum known
  sum=$(sha256sum <"$1" 2>/dev/null) || return 1
  for known in "${KNOWN[@]}"; do
    [[ ${sum%% *} != "$known" ]] || return 0
  done
  return 1
}

# Como o splash e a tela final usam o Logo.qml. Diz o que mudou, se mudou.
interface_ok() {
  local block uses
  if ! is_ours "$TARGET" && ! is_known_original "$TARGET"; then
    echo "o Logo.qml do Omarchy é de uma versão ainda não testada"
    return 1
  fi
  block=$(awk '/^  Logo \{/ { p = 1 } p { print } p && /^  \}/ { exit }' "$UI/Splash.qml" 2>/dev/null |
    sed -E 's/^ +//; /^\/\//d')
  if [[ $block != 'Logo {
id: logo
anchors.centerIn: parent
width: Math.min(810, parent.width - 80)
height: width * 19 / 81
color: window.colors.accent
}' ]]; then
    echo "a tela da senha do disco usa a logo de outro jeito"
    return 1
  fi
  uses=$(grep -oE 'width \* 19 / 81|splash/ui/Logo\.qml|\bitem\.[A-Za-z]+' "$COVER" 2>/dev/null | sort -u)
  if [[ $uses != $'item.color\nsplash/ui/Logo.qml\nwidth * 19 / 81' ]]; then
    echo "a tela final do boot usa a logo de outro jeito"
    return 1
  fi
}

# Verdadeiro se o Omarchy sabe dizer se as imagens de boot estão em dia.
tracks_images() {
  command -v omarchy-boot-sync-initcpio >/dev/null && [[ $(bode_boot_backends) != none ]]
}

images_ok() {
  ! tracks_images || [[ $(omarchy-boot-sync-initcpio --print-hash) == "$(cat "$BUILT" 2>/dev/null)" ]]
}

changed=false

update_images() {
  [[ $mode != files ]] || return 0
  if tracks_images; then
    images_ok && return 0
    echo "Atualizando as imagens de boot (initramfs)..."
    # Só refaz se algum arquivo do splash mudou desde a última imagem.
    sudo omarchy-boot-sync-initcpio
  elif $changed; then
    echo "Atualizando as imagens de boot (initramfs)..."
    bode_rebuild_boot_images
  fi || {
    echo "Erro: as imagens de boot não foram refeitas; a senha do disco continua com a tela anterior." >&2
    return 1
  }
}

# Troca o arquivo de uma vez, para nunca existir um Logo.qml pela metade.
put() {
  sudo install -o root -g root -m 644 "$1" "$TARGET.bode-new"
  sudo mv -fT "$TARGET.bode-new" "$TARGET"
  changed=true
}

restore() {
  if ! is_known_original "$ORIGINAL"; then
    echo "Erro: não achei o Logo.qml original guardado em $ORIGINAL." >&2
    echo "Reinstale o pacote omarchy-settings para trazê-lo de volta." >&2
    return 1
  fi
  put "$ORIGINAL"
}

if [[ $mode == remove ]]; then
  if is_ours "$TARGET"; then
    restore
    update_images
    echo "Logo do Omarchy de volta na senha do disco, no login e na tela final."
  fi
  [[ ! -e $ORIGINAL ]] || sudo rm -f "$ORIGINAL"
  exit 0
fi

if [[ ! -f $TARGET ]] || ! bode_uses_omarchy_splash; then
  echo "O splash do Omarchy não está em uso neste boot; o Logo.qml fica como está."
  exit 0
fi

[[ -f $SRC ]] || { echo "Erro: $SRC não encontrado." >&2; exit 1; }

if ! reason=$(interface_ok); then
  echo "Aviso: $reason." >&2
  echo "Por segurança a logo B0DE não foi posta ali; fica a do Omarchy." >&2
  [[ $mode != check ]] || exit 1
  if is_ours "$TARGET"; then restore; fi
  update_images
  exit 0
fi

if [[ $mode == check ]]; then
  if cmp -s "$SRC" "$TARGET" && images_ok; then
    echo "Logo B0DE da senha do disco, do login e da tela final já está aplicada."
    exit 0
  fi
  echo "Logo B0DE da senha do disco, do login e da tela final NÃO aplicada."
  exit 1
fi

if ! cmp -s "$SRC" "$TARGET"; then
  echo "Instalando a logo B0DE na senha do disco, no login e na tela final..."
  if ! is_ours "$TARGET"; then
    sudo install -D -o root -g root -m 644 "$TARGET" "$ORIGINAL"
  fi
  put "$SRC"
fi
update_images
