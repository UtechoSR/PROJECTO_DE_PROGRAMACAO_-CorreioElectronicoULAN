#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

fail() {
  printf '\nA instalação parou: %s\n' "$1" >&2
  printf 'Corrige a situação indicada e volta a executar: ./scripts/setup.sh\n' >&2
  exit 1
}

if ! command -v apt-get >/dev/null 2>&1; then
  fail "Este instalador automático foi preparado para Ubuntu/Debian."
fi
if [ "$(id -u)" -eq 0 ]; then
  SUDO=()
elif command -v sudo >/dev/null 2>&1; then
  SUDO=(sudo)
else
  fail "Não encontrei sudo. Instala os pacotes como administrador e volta a executar o script."
fi

APT_SOURCES_FILE="$(mktemp --suffix=.sources /tmp/correio-ulan-apt-sources.XXXXXX)"
trap 'rm -f "$APT_SOURCES_FILE"' EXIT
cat > "$APT_SOURCES_FILE" <<'APT_SOURCES'
Types: deb
URIs: http://archive.ubuntu.com/ubuntu/
Suites: resolute resolute-updates
Components: main universe
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg

Types: deb
URIs: http://security.ubuntu.com/ubuntu/
Suites: resolute-security
Components: main universe
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
APT_SOURCES
APT_OPTIONS=(-o "Dir::Etc::sourcelist=$APT_SOURCES_FILE" -o Dir::Etc::sourceparts=- -o Acquire::ForceIPv4=true -o Acquire::Retries=3 -o Acquire::http::Timeout=30)

printf '\n[1/4] A actualizar os arquivos oficiais principais do Ubuntu...\n'
if ! "${SUDO[@]}" apt-get "${APT_OPTIONS[@]}" update; then
  fail "Não foi possível actualizar os arquivos oficiais do Ubuntu. Verifica a ligação à Internet e volta a executar o instalador."
fi

printf '\n[2/4] A instalar Ruby e bibliotecas através do Ubuntu (sem descarregar gems do RubyGems)...\n'
if ! "${SUDO[@]}" apt-get "${APT_OPTIONS[@]}" install -y \
  ruby-full ruby-dev ruby-bundler build-essential libsqlite3-dev pkg-config ca-certificates \
  ruby-sinatra ruby-sequel ruby-sqlite3 ruby-bcrypt ruby-rackup ruby-rack-test \
  ruby-minitest puma rake; then
  fail "O Ubuntu não conseguiu instalar os pacotes Ruby. Confirma a saída acima e que o componente Universe está activo."
fi

printf '\n[3/4] A confirmar Ruby e dependências...\n'
if ! ruby -e 'abort "Ruby 3.3+ necessário; encontrado #{RUBY_VERSION}" if Gem::Version.new(RUBY_VERSION) < Gem::Version.new("3.3"); require "sinatra/base"; require "sequel"; require "sqlite3"; require "bcrypt"; require "rackup"; puts "Ruby #{RUBY_VERSION} e bibliotecas carregadas."'; then
  fail "Uma biblioteca não carregou correctamente depois da instalação."
fi
if ! command -v puma >/dev/null 2>&1; then
  fail "O comando puma não foi instalado."
fi

printf '\n[4/4] A preparar a base de dados e as contas de demonstração...\n'
if ! rake db:seed; then
  fail "Não foi possível preparar a base de dados."
fi

printf '\nInstalação concluída. A iniciar o Correio ULAN.\n'
printf 'Palavra-passe das contas de demonstração: ulan123\n'
rm -f "$APT_SOURCES_FILE"
trap - EXIT
"$ROOT_DIR/scripts/allow-lan-access.sh"
LAN_IP="$("$ROOT_DIR/scripts/lan-ip.sh")"
printf 'Endereço para este computador: http://127.0.0.1:9292\n'
if [ -n "$LAN_IP" ]; then
  printf 'Endereço para outros dispositivos na rede: http://%s:9292\n' "$LAN_IP"
  printf 'Parar o servidor: Ctrl+C\n'
  exec puma --bind tcp://127.0.0.1:9292 --bind "tcp://${LAN_IP}:9292" config.ru
else
  printf 'Não encontrei um IPv4 privado; o servidor ficará acessível apenas neste computador.\n'
  printf 'Parar o servidor: Ctrl+C\n'
  exec puma --bind tcp://127.0.0.1:9292 config.ru
fi
