# dotfiles

Configuração do Neovim e do tmux.

## Máquina nova (Ubuntu/Debian x86_64)

```bash
sudo apt install -y git
git clone https://github.com/Caio-de-Souza-Marinho/dotfiles ~/dotfiles
~/dotfiles/setup.sh
```

O script instala os pacotes do sistema, Neovim 0.10.2, Node, JDK 25, plugins,
LSPs e formatadores, e cria os symlinks. Configs que já existam viram
`*.bak.<data>`. Pode ser rodado de novo sem problema.

| Opção | Efeito |
|---|---|
| `--no-java` | não instala o JDK 25 (o nvim ainda baixa as ferramentas de Java do Mason ao abrir) |
| `--links-only` | só cria os symlinks |

## Limitações

- O Mason pode falhar ao instalar o `jdtls` (LSP de Java) quando o link do
  registry fica desatualizado. O script avisa e segue; tente depois com
  `:MasonInstall jdtls`.

## Passos manuais

- **Nerd Font** no terminal (por SSH, na máquina de onde você acessa).
- **WakaTime**: `:WakaTimeApiKey` no nvim.
