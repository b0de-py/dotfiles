# shellcheck shell=bash
# Funções de bootloader usadas pelo apply_theme.sh, bode-plymouth.sh e
# bode-boot-theme.hook. É para carregar com `source`, não para executar.

# Bootloaders em uso, um por linha: limine, systemd-boot ou none. Quem responde
# é o Omarchy (4.6+), que não olha o limine.conf: um arquivo que sobrou ou um
# /boot ilegível sem sudo não mudam o resultado. Durante a troca do Limine para
# o systemd-boot saem os dois, porque os dois precisam ficar em dia.
bode_boot_backends() {
  local backends
  if command -v omarchy-boot-backend >/dev/null &&
    backends=$(omarchy-boot-backend --managed) && [[ -n $backends ]]; then
    printf '%s\n' "$backends"
  elif command -v limine-mkinitcpio >/dev/null; then
    # Omarchy anterior ao 4.6, que não tem o omarchy-boot-backend.
    echo limine
  else
    echo none
  fi
}

# bode_boot_uses limine|systemd-boot
bode_boot_uses() {
  local backends
  backends=$(bode_boot_backends)
  [[ $'\n'$backends$'\n' == *$'\n'"$1"$'\n'* ]]
}

# Verdadeiro se o omarchy-plymouth-set ainda aplica o tema (Omarchy até o 4.5).
# O 4.6.0 removeu o comando e o 4.6.2 o trouxe de volta só como um aviso, que
# sai com 0 sem mudar nada. Por isso não basta ele existir.
bode_has_plymouth_set() {
  local cmd
  cmd=$(command -v omarchy-plymouth-set) && grep -q '/usr/share/plymouth' "$cmd"
}

# Refaz as imagens de boot com o comando do bootloader em uso.
bode_rebuild_boot_images() {
  if bode_boot_uses systemd-boot; then
    # O mkinitcpio sozinho não publica a imagem que o systemd-boot inicia; o
    # omarchy-boot-rebuild publica (e cobre o Limine também, durante a troca).
    sudo omarchy-boot-rebuild
  elif command -v limine-mkinitcpio >/dev/null; then
    sudo limine-mkinitcpio
  else
    sudo mkinitcpio -P
  fi
}

# Verdadeiro quando quem pede a senha do disco é o splash do próprio Omarchy
# (4.6+) e não o Plymouth. Mesma leitura do omarchy-update-boot-splash.
bode_uses_omarchy_splash() {
  local etc=${BODE_MKINITCPIO_ETC:-/etc} hooks
  # shellcheck disable=SC2016
  hooks=$(bash -c 'source <(cat -- "$1"/mkinitcpio.conf "$1"/mkinitcpio.conf.d/*.conf 2>/dev/null) && echo " ${HOOKS[*]} "' _ "$etc") || return 1
  [[ $hooks == *" omarchy-splash "* ]]
}
