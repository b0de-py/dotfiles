# Omarchy Custom Boot Theme (Bode)

Identidade visual B0DE (logo + amarelo `#ffcc00` sobre preto `#000000`) no bootloader (só no Limine), na tela de boot/desbloqueio (Plymouth), na tela de login (SDDM) e no terminal (fastfetch) do Omarchy Quattro.

## Arquivos
- `apply_theme.sh`: aplica o tema de boot (logo e fundo preto no Plymouth/SDDM via `omarchy plymouth set` até o Omarchy 4.5, ou só no Plymouth via `bode-plymouth.sh` no 4.6+; fundo do console do Plymouth) e refaz as imagens de boot. As cores do `/boot/limine.conf` só entram quando o Limine é o bootloader em uso.
- `bode-boot-theme.hook`: hook de `post-update` que reaplica o tema quando um `omarchy update` volta os arquivos do pacote `omarchy-settings` para o padrão. As cores do Limine só são conferidas quando ele está em uso. Só pede sudo se algo tiver sido sobrescrito.
- `bode-plymouth.sh`: no Omarchy 4.6+ (que removeu o `omarchy-plymouth-set`) gera as imagens do Plymouth com o ImageMagick: logo B0DE, fundo preto, campo de senha/cadeado/bolinhas em amarelo e barra de carregamento com trilha cinza escuro e preenchimento amarelo. `--check` só confere e `--build DIR` gera numa pasta para pré-visualizar, sem sudo. O `apply_theme.sh` e o hook chamam esse script quando o `omarchy-plymouth-set` não existe ou é só o aviso que o 4.6.2+ deixou no lugar.
- `bode-boot-lib.sh`: funções que os três usam para saber o bootloader em uso e refazer as imagens de boot. Não é para executar.
- `logo-bode.png`: a logo usada no boot, no login e no terminal.

## Limine ou systemd-boot

Desde o Omarchy 4.6, uma instalação nova em UEFI normalmente usa systemd-boot; quem só atualizou continua no Limine. Os scripts perguntam ao `omarchy-boot-backend` qual está em uso, então um `limine.conf` que sobrou não conta:

| Em uso | Cores do bootloader | Imagens de boot |
| --- | --- | --- |
| Limine | amarelo/preto no `limine.conf` + `limine-enroll-config` | `limine-mkinitcpio` |
| systemd-boot | nada a fazer | `omarchy-boot-rebuild` |

> **Limite do 4.6+:** o Omarchy trocou o Plymouth por um splash próprio na tela de senha do disco (hook `omarchy-splash` do mkinitcpio) e o SDDM pelo greetd no login. Essas telas não usam a logo do Plymouth: numa instalação nova o tema é aplicado sem erro, mas a logo B0DE não aparece nelas. O `apply_theme.sh` avisa quando é o caso. Quem atualizou e manteve o hook `plymouth` em `/etc/mkinitcpio.conf.d/` continua vendo a logo no desbloqueio.

## Como instalar em uma máquina nova

1. Aplique o tema de boot (pede a senha de administrador):
   ```bash
   bash ~/codes/github/dotfiles/omarchy-theme/apply_theme.sh
   ```

2. Instale o hook para o tema sobreviver às atualizações:
   ```bash
   omarchy hook install post-update ~/codes/github/dotfiles/omarchy-theme/bode-boot-theme.hook
   ```

   O hook é copiado para `~/.config/omarchy/hooks/`; rode o comando de novo quando o arquivo mudar no repo.

3. Reinicie a máquina para ver o novo boot.

> No Quattro os temas do Plymouth e do SDDM ficam em `/usr/share`, que pertence ao pacote `omarchy-settings`. Por isso o `apply_theme.sh` sozinho não basta: sem o hook, a próxima atualização desse pacote traz a logo do Omarchy de volta.

## Logo no terminal

- `omarchy/branding/about.png` (cópia da `logo-bode.png`) vai em `~/.config/omarchy/branding/about.png`; o `about.txt` (arte ASCII B0DE) é a logo que o fastfetch padrão do Omarchy usa fora do foot.
- `bash/ff-logo.sh` define `ff_logo`, que no foot mostra a logo em sixel empilhada na altura do fastfetch e escolhe a config (`fastfetch/compact*.jsonc`) que cabe na janela sem rolar. Veja o README principal para o trecho do `.bashrc`.
