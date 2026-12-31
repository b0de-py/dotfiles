#!/bin/bash
# Deixa o Vivaldi como navegador padrão e grava uma lista reserva, que mantém os
# links nele quando a lista principal estraga (o porquê está no README).
#   - principal: ~/.config/mimeapps.list, escrita pelo xdg-settings/xdg-mime;
#   - reserva: ~/.local/share/applications/mimeapps.list, que o Omarchy lê depois.
# Só mexe no que estiver diferente, preserva as outras entradas e faz backup
# (<arquivo>.bak-<data>) antes de mudar. Não usa sudo.
#
# Uso: vivaldi-padrao.sh            aplica
#      vivaldi-padrao.sh --check    só confere, sem mudar nada (sai com 1 se
#                                   faltar a reserva ou o padrão for outro)
set -euo pipefail

APP=vivaldi-stable.desktop
DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
PRINCIPAL=${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list
RESERVA=$DATA_HOME/applications/mimeapps.list
TIPOS_RESERVA=(x-scheme-handler/http x-scheme-handler/https text/html)
TIPOS_PRINCIPAL=("${TIPOS_RESERVA[@]}" x-scheme-handler/mailto)

erro() { echo "Erro: $*" >&2; exit 1; }

vivaldi_instalado() {
    local dir dirs
    command -v vivaldi-stable >/dev/null || return 1
    IFS=: read -ra dirs <<<"$DATA_HOME:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for dir in "${dirs[@]}"; do
        if [[ -f $dir/applications/$APP ]]; then return 0; fi
    done
    return 1
}

# lista_ok <arquivo> <tipo>...: todos os tipos apontam pro Vivaldi?
lista_ok() {
    local arquivo=$1 tipo valor
    shift
    [[ -f $arquivo ]] || return 1
    for tipo in "$@"; do
        valor=$(awk -v chave="$tipo=" '
            /^\[/ { dentro = (index($0, "[Default Applications]") == 1) }
            dentro && index($0, chave) == 1 { print substr($0, length(chave) + 1); exit }
        ' "$arquivo")
        [[ ${valor%%;*} == "$APP" ]] || return 1
    done
}

navegador_atual() { omarchy-cmd-default-browser 2>/dev/null || true; }

backup() {
    [[ -f $1 ]] || return 0
    local copia
    copia=$1.bak-$(date +%Y%m%d-%H%M%S)
    cp -pL "$1" "$copia"
    echo "Backup: $copia"
}

# Troca (ou acrescenta) só as linhas dos TIPOS_RESERVA em [Default Applications].
grava_reserva() {
    local destino origem tmp
    mkdir -p "${RESERVA%/*}"
    destino=$(realpath -m "$RESERVA")
    tmp=$(mktemp "$destino.XXXXXX")
    if [[ -f $destino ]]; then
        origem=$destino
        chmod --reference="$destino" "$tmp"
    else
        origem=/dev/null
        chmod 644 "$tmp"
    fi
    awk -v app="$APP" -v tipos="${TIPOS_RESERVA[*]}" '
        function grava(   i) {
            for (i = 1; i <= n; i++) print tipo[i] "=" app
            gravou = 1
        }
        BEGIN { n = split(tipos, tipo, " "); for (i = 1; i <= n; i++) nosso[tipo[i]] = 1 }
        /^\[/ {
            dentro = (index($0, "[Default Applications]") == 1)
            print
            if (dentro && !gravou) grava()
            next
        }
        dentro { chave = $0; sub(/=.*/, "", chave); if (chave in nosso) next }
        { print }
        END { if (!gravou) { if (NR) print ""; print "[Default Applications]"; grava() } }
    ' "$origem" >"$tmp"
    mv "$tmp" "$destino"
}

confere() {
    local ok=0 atual
    if lista_ok "$PRINCIPAL" "${TIPOS_PRINCIPAL[@]}"; then
        echo "ok      principal: $PRINCIPAL"
    else
        echo "aviso   principal não aponta tudo pro Vivaldi: $PRINCIPAL (rode sem --check para arrumar)"
    fi
    if lista_ok "$RESERVA" "${TIPOS_RESERVA[@]}"; then
        echo "ok      reserva: $RESERVA"
    else
        echo "falta   reserva: $RESERVA"
        ok=1
    fi
    atual=$(navegador_atual)
    if [[ $atual == "$APP" ]]; then
        echo "ok      navegador padrão no Omarchy: $atual"
    else
        echo "errado  navegador padrão no Omarchy: ${atual:-nenhum}"
        ok=1
    fi
    return "$ok"
}

case ${1:-} in
"" | --check) ;;
*) echo "Uso: ${0##*/} [--check]" >&2; exit 2 ;;
esac

command -v omarchy-cmd-default-browser >/dev/null || erro "omarchy-cmd-default-browser não encontrado; este script é para o Omarchy."
vivaldi_instalado || erro "o Vivaldi não está instalado. Instale com: omarchy pkg add vivaldi"

if [[ ${1:-} == --check ]]; then
    if confere; then exit 0; else exit 1; fi
fi

if lista_ok "$PRINCIPAL" "${TIPOS_PRINCIPAL[@]}"; then
    echo "Lista principal já está certa; não mexi."
else
    mkdir -p "${PRINCIPAL%/*}" "$DATA_HOME/applications"
    backup "$PRINCIPAL"
    # Sem o env, o xdg-settings lê de volta o omarchy-browser.desktop e falha no meio.
    env -u BROWSER XDG_CURRENT_DESKTOP= xdg-settings set default-web-browser "$APP" ||
        erro "o xdg-settings não conseguiu definir o Vivaldi."
    XDG_CURRENT_DESKTOP= xdg-mime default "$APP" x-scheme-handler/mailto
    echo "Lista principal atualizada: $PRINCIPAL"
fi

if lista_ok "$RESERVA" "${TIPOS_RESERVA[@]}"; then
    echo "Lista reserva já está certa; não mexi."
else
    backup "$RESERVA"
    grava_reserva
    echo "Lista reserva gravada: $RESERVA"
fi

confere || erro "o Vivaldi ainda não é o navegador padrão (veja acima)."
