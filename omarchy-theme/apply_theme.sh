#!/bin/bash
set -Eeuo pipefail

# Aplica o tema de boot B0DE no Omarchy Quattro: logo e fundo preto no Plymouth
# (boot/desbloqueio) e no SDDM (login), e cores amarelo/preto no Limine quando
# ele é o bootloader em uso (com systemd-boot essa parte é pulada). No 4.6+,
# também as cores do splash novo e a logo do desligamento (bode-splash.sh).
# Rode como seu usuário; ele pede sudo onde precisa.

SCRIPT_DIR=$(dirname "$(realpath "$0")")
LOGO=$SCRIPT_DIR/logo-bode.png
LIMINE_CONF=${BODE_LIMINE_CONF:-/boot/limine.conf}
THEME=${BODE_PLYMOUTH_THEME:-/usr/share/plymouth/themes/omarchy}
# Mesma referência usada pelo bode-boot-theme.hook para saber se o tema foi sobrescrito.
APPLIED=${XDG_STATE_HOME:-$HOME/.local/state}/bode-boot-theme/logo.png

# shellcheck source=bode-boot-lib.sh
source "$SCRIPT_DIR/bode-boot-lib.sh"

uses_limine=false
if bode_boot_uses limine; then uses_limine=true; fi

echo "Validando pré-requisitos..."
required=("$LOGO")
if $uses_limine; then required+=("$LIMINE_CONF"); fi
required+=("$THEME/omarchy.plymouth")
for file in "${required[@]}"; do
    if ! sudo test -f "$file"; then
        echo "Erro: $file não encontrado. Abortando." >&2
        exit 1
    fi
done

echo "Aplicando logo, fundo preto e barra amarela no Plymouth..."
if bode_has_plymouth_set; then
    # Omarchy até o 4.5: a ferramenta do próprio Omarchy gera as imagens.
    omarchy-plymouth-set 000000 ffcc00 "$LOGO"
    install -D -m 644 "$THEME/logo.png" "$APPLIED"
    # Fundo das mensagens de texto do boot (Esc no Plymouth); o omarchy-plymouth-set não mexe nele.
    sudo sed -i 's/^ConsoleLogBackgroundColor=.*/ConsoleLogBackgroundColor=0x000000/' "$THEME/omarchy.plymouth"
else
    # Omarchy 4.6+: gera as imagens com o ImageMagick e já recompõe o initramfs.
    "$SCRIPT_DIR/bode-plymouth.sh"
fi

if $uses_limine; then
    echo "Aplicando as cores do Limine (amarelo: ffcc00 e fundo preto: 000000)..."
    sudo sed -i -E \
        -e 's/^(interface_branding_color|interface_help_color|interface_help_color_bright|term_foreground|term_foreground_bright):.*/\1: ffcc00/' \
        -e 's/^(term_background|term_background_bright|backdrop):.*/\1: 000000/' \
        -e 's/^(term_palette|term_palette_bright):.*/\1: 000000;ffcc00;ffcc00;ffcc00;ffcc00;ffcc00;ffcc00;ffcc00/' \
        "$LIMINE_CONF"

    echo "Registrando a configuração do Limine (limine-enroll-config)..."
    sudo limine-enroll-config
else
    echo "Limine não está em uso; pulando as cores do bootloader."
fi

echo "Atualizando as imagens de boot (initramfs)..."
bode_rebuild_boot_images

echo "Aplicando as cores do splash novo do Omarchy e a logo do desligamento..."
"$SCRIPT_DIR/bode-splash.sh" ||
    echo "Aviso: essa parte falhou (motivo acima); o resto do tema foi aplicado." >&2

echo "Pronto! Reinicie para ver o novo boot."
if bode_uses_omarchy_splash; then
    echo "Aviso: neste Omarchy quem pede a senha do disco é o splash do próprio sistema, não o"
    echo "Plymouth. Ele fica em preto e amarelo, mas com o nome Omarchy: a logo ali é fixa"
    echo "(detalhes no README do omarchy-theme)."
fi
echo "Para reaplicar sozinho depois de cada 'omarchy update':"
echo "  omarchy hook install post-update $SCRIPT_DIR/bode-boot-theme.hook"
