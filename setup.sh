#!/usr/bin/env bash
# Instala tudo que o nvim e o tmux deste repo precisam (Ubuntu/Debian x86_64).
# Pode ser rodado de novo: o que já está instalado é pulado.

set -euo pipefail

NVIM_VERSION="0.10.2" # os plugins estão travados para a 0.10
NVIM_SHA256="9f696e635d503b844e4e78e88a22bcf512a78f288bf471379afc3d0004e15217"
NODE_MAJOR=24
JDK_MAJOR=25 # exigido pelo jdtls 1.62+

DOTFILES="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
OPT="$HOME/.local/opt"
BIN="$HOME/.local/bin"
ENV_FILE="$HOME/.config/dotfiles/env.sh"

INSTALL_JAVA=1
LINKS_ONLY=0
WARNINGS=()

usage() {
	cat <<USAGE
Uso: ./setup.sh [opções]
  --no-java     não instala o JDK $JDK_MAJOR (o nvim ainda baixa as ferramentas de Java ao abrir)
  --links-only  só cria os symlinks, sem instalar nada
  -h, --help    mostra esta ajuda
USAGE
}

for arg in "$@"; do
	case "$arg" in
		--no-java) INSTALL_JAVA=0 ;;
		--links-only) LINKS_ONLY=1 ;;
		-h | --help) usage; exit 0 ;;
		*) usage >&2; exit 1 ;;
	esac
done

log() { printf '\n\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mAVISO:\033[0m %s\n' "$*" >&2; WARNINGS+=("$*"); }
die() { printf '\033[1;31mERRO:\033[0m %s\n' "$*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# download <url> <sha256> <destino>
download() {
	curl -fSL --retry 3 --no-progress-meter -o "$3" "$1"
	echo "$2  $3" | sha256sum -c --quiet - || die "checksum não confere: $1"
}

# unpack <arquivo> <destino>: extrai ao lado e só então troca, para uma
# interrupção não deixar uma instalação pela metade
unpack() {
	rm -rf "$2.new"
	mkdir -p "$2.new"
	tar -xf "$1" -C "$2.new" --strip-components=1
	rm -rf "$2"
	mv "$2.new" "$2"
	rm -f "$1"
}

# link <origem no repo> <destino>: faz backup do que não for symlink
link() {
	mkdir -p "$(dirname "$2")"
	if [ -e "$2" ] && [ ! -L "$2" ]; then
		local backup
		backup="$2.bak.$(date +%Y%m%d%H%M%S)"
		mv "$2" "$backup"
		echo "backup: $backup"
	fi
	ln -sfn "$1" "$2"
}

create_links() {
	log "Symlinks"
	local file
	link "$DOTFILES/nvim/init.lua" "$HOME/.config/nvim/init.lua"
	link "$DOTFILES/nvim/lazy-lock.json" "$HOME/.config/nvim/lazy-lock.json"
	link "$DOTFILES/nvim/ftplugin" "$HOME/.config/nvim/ftplugin"
	for file in "$DOTFILES"/nvim/lua/*; do
		link "$file" "$HOME/.config/nvim/lua/$(basename "$file")"
	done
	link "$DOTFILES/tmux/tmux.conf" "$HOME/.tmux.conf"
}

install_packages() {
	log "Pacotes do sistema"
	local pkgs=(
		build-essential ca-certificates curl git python3 python3-venv
		ripgrep tar tmux unzip wget xz-utils
	)
	local missing=() pkg
	for pkg in "${pkgs[@]}"; do
		[ "$(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null)" = "install ok installed" ] || missing+=("$pkg")
	done
	if [ ${#missing[@]} -eq 0 ]; then
		echo "já instalados"
		return
	fi
	local sudo=()
	if [ "$(id -u)" -ne 0 ]; then
		command -v sudo >/dev/null || die "instale o sudo ou rode como root"
		sudo=(sudo)
	fi
	"${sudo[@]}" apt-get update -qq
	"${sudo[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${missing[@]}"
}

install_nvim() {
	log "Neovim $NVIM_VERSION"
	if command -v nvim >/dev/null && [[ "$(nvim --version)" == "NVIM v${NVIM_VERSION%.*}."* ]]; then
		echo "já instalado: $(command -v nvim)"
		return
	fi
	download "https://github.com/neovim/neovim/releases/download/v$NVIM_VERSION/nvim-linux64.tar.gz" \
		"$NVIM_SHA256" "$TMP/nvim.tar.gz"
	unpack "$TMP/nvim.tar.gz" "$OPT/nvim"
	ln -sfn "$OPT/nvim/bin/nvim" "$BIN/nvim"
}

install_node() {
	log "Node $NODE_MAJOR"
	local major=0
	if command -v node >/dev/null && command -v npm >/dev/null; then
		major="$(node -p 'process.versions.node.split(".")[0]')"
	fi
	if [ "$major" -ge 20 ]; then
		echo "já instalado: $(command -v node) (v$major)"
		return
	fi
	local base="https://nodejs.org/dist/latest-v$NODE_MAJOR.x" sum file
	curl -fsSL --retry 3 -o "$TMP/node.sums" "$base/SHASUMS256.txt"
	read -r sum file < <(grep 'linux-x64\.tar\.xz$' "$TMP/node.sums") || die "Node: release não encontrado"
	download "$base/$file" "$sum" "$TMP/node.tar.xz"
	unpack "$TMP/node.tar.xz" "$OPT/node"
	local tool
	for tool in node npm npx; do ln -sfn "$OPT/node/bin/$tool" "$BIN/$tool"; done
}

# major do JDK em um diretório, ou 0
jdk_major() {
	local major
	major="$(sed -n 's/^JAVA_VERSION="\([0-9]*\).*/\1/p' "$1/release" 2>/dev/null || true)"
	echo "${major:-0}"
}

install_jdk() {
	log "JDK $JDK_MAJOR"
	local dest="$HOME/jdk/jdk-$JDK_MAJOR"
	if [ -n "${JAVA_HOME:-}" ] && [ "$(jdk_major "$JAVA_HOME")" -ge "$JDK_MAJOR" ]; then
		echo "já instalado: $JAVA_HOME"
		return
	fi
	if [ "$(jdk_major "$dest")" -lt "$JDK_MAJOR" ]; then
		local api="https://api.adoptium.net/v3/assets/latest/$JDK_MAJOR/hotspot" url sum
		curl -fsSL --retry 3 -o "$TMP/jdk.json" "$api?architecture=x64&image_type=jdk&os=linux&vendor=eclipse"
		read -r url sum < <(python3 -c '
import json, sys
p = json.load(open(sys.argv[1]))[0]["binary"]["package"]
print(p["link"], p["checksum"])' "$TMP/jdk.json") || die "JDK: release não encontrado"
		download "$url" "$sum" "$TMP/jdk.tar.gz"
		unpack "$TMP/jdk.tar.gz" "$dest"
	fi
	export JAVA_HOME="$dest"
}

configure_shell() {
	log "Variáveis de ambiente"
	mkdir -p "$(dirname "$ENV_FILE")"
	{
		echo "# Gerado por $DOTFILES/setup.sh"
		echo 'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
		if [ "$INSTALL_JAVA" -eq 1 ]; then
			printf 'export JAVA_HOME=%q\n' "$JAVA_HOME"
			echo 'case ":$PATH:" in *":$JAVA_HOME/bin:"*) ;; *) export PATH="$JAVA_HOME/bin:$PATH" ;; esac'
		fi
	} >"$ENV_FILE"

	local rc line='[ -f "$HOME/.config/dotfiles/env.sh" ] && . "$HOME/.config/dotfiles/env.sh"'
	touch "$HOME/.bashrc"
	for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
		[ -f "$rc" ] || continue
		grep -qF "$line" "$rc" || printf '\n# dotfiles\n%s\n' "$line" >>"$rc"
	done
	echo "$ENV_FILE"
}

install_tmux_plugins() {
	log "Plugins do tmux"
	local tpm="$HOME/.tmux/plugins/tpm"
	[ -d "$tpm" ] || git clone -q --depth 1 https://github.com/tmux-plugins/tpm "$tpm"
	# Servidor isolado (TMUX_TMPDIR), para não mexer em sessões abertas
	(
		unset TMUX
		export TMUX_TMPDIR="$TMP"
		tmux new-session -d
		status=0
		"$tpm/bin/install_plugins" || status=$?
		tmux kill-server || true
		exit "$status"
	) || warn "plugins do tmux: abra o tmux e tecle prefix + I"
}

install_nvim_plugins() {
	# O WakaTime pediria a chave da API, o que trava o modo headless
	local nvim=(nvim --headless --cmd "let g:loaded_wakatime=1")

	log "Plugins do nvim (versões do lazy-lock.json)"
	# O init.lua clonaria o lazy.nvim mais novo; aqui usamos a versão travada
	local lazy="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim" commit
	if [ ! -d "$lazy" ]; then
		commit="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["lazy.nvim"]["commit"])' \
			"$DOTFILES/nvim/lazy-lock.json")"
		git clone -q --filter=blob:none https://github.com/folke/lazy.nvim.git "$TMP/lazy.nvim"
		git -C "$TMP/lazy.nvim" -c advice.detachedHead=false checkout -q "$commit"
		mkdir -p "$(dirname "$lazy")"
		mv "$TMP/lazy.nvim" "$lazy"
	fi
	timeout 900 "${nvim[@]}" "+Lazy! restore" +qa </dev/null || warn "plugins do nvim: rode :Lazy restore"

	log "Parsers, LSPs e formatadores (pode demorar)"
	DOTFILES_JAVA="$INSTALL_JAVA" timeout 1800 "${nvim[@]}" \
		"+luafile $DOTFILES/scripts/nvim-tools.lua" </dev/null ||
		warn "algumas ferramentas do nvim falharam (veja acima); tente de novo com :Mason"
	echo
}

[ "$(id -u)" -ne 0 ] || [ -z "${SUDO_USER:-}" ] || die "não use sudo; o script pede a senha quando precisar"

if [ "$LINKS_ONLY" -eq 1 ]; then
	create_links
	exit 0
fi

command -v apt-get >/dev/null || die "só Ubuntu/Debian; use --links-only e instale o resto à mão"
[ "$(uname -m)" = "x86_64" ] || die "só x86_64: o Neovim $NVIM_VERSION não tem binário para $(uname -m)"

mkdir -p "$OPT" "$BIN"
export PATH="$BIN:$PATH"

install_packages
install_nvim
install_node
[ "$INSTALL_JAVA" -eq 0 ] || install_jdk
configure_shell
create_links
install_tmux_plugins
install_nvim_plugins

log "Pronto. Abra um novo terminal (ou rode: . $ENV_FILE)"
echo "Falta à mão: uma Nerd Font no terminal e a chave do WakaTime (:WakaTimeApiKey)."
if [ ${#WARNINGS[@]} -gt 0 ]; then
	printf '\nCom avisos:\n'
	printf '  - %s\n' "${WARNINGS[@]}"
fi
