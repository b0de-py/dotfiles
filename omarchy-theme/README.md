# Omarchy Custom Boot Theme (Bode)

Identidade visual B0DE (logo + amarelo `#ffcc00` sobre preto `#000000`) no bootloader (só no Limine), na tela de boot/desbloqueio (Plymouth), na tela de login (SDDM ou, no 4.6+, o login novo), na tela de desligar e no terminal (fastfetch) do Omarchy Quattro.

## Arquivos
- `apply_theme.sh`: aplica o tema de boot (logo e fundo preto no Plymouth/SDDM via `omarchy plymouth set` até o Omarchy 4.5, ou só no Plymouth via `bode-plymouth.sh` no 4.6+; fundo do console do Plymouth) e refaz as imagens de boot. As cores do `/boot/limine.conf` só entram quando o Limine é o bootloader em uso.
- `bode-boot-theme.hook`: hook de `post-update` que reaplica o tema quando um `omarchy update` volta os arquivos do pacote `omarchy-settings` para o padrão. As cores do Limine só são conferidas quando ele está em uso. Só pede sudo se algo tiver sido sobrescrito.
- `bode-plymouth.sh`: no Omarchy 4.6+ (que removeu o `omarchy-plymouth-set`) gera as imagens do Plymouth com o ImageMagick: logo B0DE, fundo preto, campo de senha/cadeado/bolinhas em amarelo e barra de carregamento com trilha cinza escuro e preenchimento amarelo. `--check` só confere e `--build DIR` gera numa pasta para pré-visualizar, sem sudo. O `apply_theme.sh` e o hook chamam esse script quando o `omarchy-plymouth-set` não existe ou é só o aviso que o 4.6.2+ deixou no lugar.
- `bode-splash.sh`: no Omarchy 4.6+, põe a logo B0DE em preto e amarelo na tela de senha do disco, no login e na tela final do boot, e troca o ícone do Omarchy pela logo ao desligar e reiniciar. `--check` só confere, `--build DIR` só gera a imagem do desligamento e `--remove` desfaz tudo. O `apply_theme.sh` e o hook chamam esse script; em versão sem o splash novo ele avisa e segue.
- `bode-logo.sh`: a parte da logo, chamada pelo `bode-splash.sh`. Só troca o `Logo.qml` do Omarchy se ele for uma versão conhecida.
- `splash/Logo.qml`: a logo em vetor, gerada da `logo-bode.png` pelo `splash/gerar-logo.py`. Rode o gerador de novo se a logo mudar.
- `splash/`: o que o `bode-splash.sh` instala no sistema (veja [Splash, login e desligamento](#splash-login-e-desligamento-46)).
- `bode-boot-lib.sh`: funções que os scripts usam para saber o bootloader em uso e refazer as imagens de boot. Não é para executar.
- `logo-bode.png`: a logo usada no boot, no login e no terminal.
- `preview-boot.png`: como fica a tela da senha do disco.

## Limine ou systemd-boot

Desde o Omarchy 4.6, uma instalação nova em UEFI normalmente usa systemd-boot; quem só atualizou continua no Limine. Os scripts perguntam ao `omarchy-boot-backend` qual está em uso, então um `limine.conf` que sobrou não conta:

| Em uso | Cores do bootloader | Imagens de boot |
| --- | --- | --- |
| Limine | amarelo/preto no `limine.conf` + `limine-enroll-config` | `limine-mkinitcpio` |
| systemd-boot | nada a fazer | `omarchy-boot-rebuild` |

> **Splash ou Plymouth:** no 4.6+ o Omarchy trocou o Plymouth por um splash próprio na senha do disco (hook `omarchy-splash` do mkinitcpio) e o SDDM pelo greetd no login. A logo nessas telas só é trocada onde o splash novo está em uso. Quem atualizou e manteve o hook `plymouth` em `/etc/mkinitcpio.conf.d/` continua como estava, com a logo B0DE do Plymouth no desbloqueio.

## Splash, login e desligamento (4.6+)

![Tela da senha do disco com a logo B0DE](preview-boot.png)

| Tela | O que muda | Onde fica |
| --- | --- | --- |
| Senha do disco e login | fundo `#000000`, texto e destaque `#ffcc00`, erro `#ff4444` | `omarchy-splash.cred` na partição de boot e `/var/lib/omarchy/login/colors` |
| Senha do disco, login e tela final do boot | logo B0DE no lugar do nome Omarchy | `/usr/share/omarchy/default/splash/ui/Logo.qml`, que também vai na imagem de boot |
| Tela final do boot | fundo `#000000`, logo e barra `#ffcc00` | linhas `splash_*` do `colors.toml` do tema em uso |
| Desligar e reiniciar | logo B0DE no lugar do ícone do Omarchy | `/var/lib/omarchy/login/shutdown.png` |
| Bloqueio | campo de senha em preto e amarelo, vermelho no erro (o papel de parede continua atrás) | `[lock]` no [`omarchy/shell.toml`](../omarchy/shell.toml) |

Trocar de tema regrava as cores e a imagem do desligamento. Os arquivos da senha do disco, do login e do desligamento são do root, por isso o `bode-splash.sh` instala um vigia do systemd, que põe as cores e a logo de volta em um ou dois segundos, sem pedir senha:

- `/etc/systemd/system/bode-splash.path` vigia o arquivo de cores e chama o `bode-splash.service`, que também confere uma vez a cada boot.
- `/usr/local/lib/bode-splash/` guarda o script e a imagem que o serviço usa. É tudo do root e nada é lido da pasta do usuário, então mudar o repo só tem efeito depois de rodar o `bode-splash.sh` de novo (com senha).

As cores da tela final são do usuário: o `bode-splash.sh` instala o hook `~/.config/omarchy/hooks/theme-set.d/bode-theme-colors.hook`, que roda a cada troca de tema, sem senha. Não é preciso criar uma cópia do tema só para mudar as linhas `splash_*`.

O `Logo.qml` é do pacote `omarchy-settings`: um `omarchy update` traz o original de volta e o `bode-boot-theme.hook` põe a logo B0DE de novo. As imagens de boot só são refeitas quando algo mudou.

Se as cores ou a logo do desligamento não aparecerem, veja `journalctl -b -u bode-splash.service`.

### Se a logo voltar a ser a do Omarchy

O `bode-logo.sh` só troca o arquivo quando reconhece o original e a forma como as telas o usam. Se uma versão nova mudar isso, ele avisa e deixa a logo do Omarchy. Depois de conferir a versão nova, acrescente o sha256 dela na lista `KNOWN` do `bode-logo.sh`.

### Se a tela da senha do disco falhar

1. Aperte `Esc`: o splash fecha e o pedido de senha aparece em texto. Digite a senha e aperte `Enter`; nada aparece enquanto você digita. Se o próprio splash travar e fechar, o pedido em texto vem sozinho.
2. Se nem isso aparecer, desligue segurando o botão, escolha um snapshot anterior no menu de boot e entre por ele.
3. Já dentro do sistema, volte tudo ao original com o comando abaixo. Ele também funciona num console de texto (`Ctrl+Alt+F3`).

### Desfazer

Para desfazer (voltam a logo do Omarchy e as cores do tema atual, e a imagem de boot é refeita):

```bash
bash ~/codes/github/dotfiles/omarchy-theme/bode-splash.sh --remove
```

Remova também o `~/.config/omarchy/hooks/post-update.d/bode-boot-theme.hook`, senão o próximo `omarchy update` instala tudo de novo. No bloqueio, apague a seção `[lock]` do `~/.config/omarchy/shell.toml`.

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

3. Copie o `shell.toml` para a tela de bloqueio, guardando o atual (se você tiver ajustes só seus nele, copie só a seção `[lock]`):
   ```bash
   [ ! -f ~/.config/omarchy/shell.toml ] || cp ~/.config/omarchy/shell.toml ~/.config/omarchy/shell.toml.bak-$(date +%Y%m%d-%H%M%S)
   ```
   ```bash
   cp ~/codes/github/dotfiles/omarchy/shell.toml ~/.config/omarchy/shell.toml
   ```

4. Reinicie a máquina para ver o novo boot.

> No Quattro os temas do Plymouth e do SDDM ficam em `/usr/share`, que pertence ao pacote `omarchy-settings`. Por isso o `apply_theme.sh` sozinho não basta: sem o hook, a próxima atualização desse pacote traz a logo do Omarchy de volta.

## Logo no terminal

- `omarchy/branding/about.png` (cópia da `logo-bode.png`) vai em `~/.config/omarchy/branding/about.png`; o `about.txt` (arte ASCII B0DE) é a logo que o fastfetch padrão do Omarchy usa fora do foot.
- `bash/ff-logo.sh` define `ff_logo`, que no foot mostra a logo em sixel empilhada na altura do fastfetch e escolhe a config (`fastfetch/compact*.jsonc`) que cabe na janela sem rolar. Veja o README principal para o trecho do `.bashrc`.
