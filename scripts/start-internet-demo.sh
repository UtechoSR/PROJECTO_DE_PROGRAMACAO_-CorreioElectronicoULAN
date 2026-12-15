#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

fail() {
  printf '\nNão foi possível iniciar a demonstração: %s\n' "$1" >&2
  exit 1
}

command -v ruby >/dev/null 2>&1 || fail "Ruby não está instalado. Executa primeiro ./scripts/setup.sh"
command -v puma >/dev/null 2>&1 || fail "Puma não está instalado. Executa primeiro ./scripts/setup.sh"
command -v curl >/dev/null 2>&1 || fail "O comando curl não está instalado. Instala-o com: sudo apt install curl"
command -v dpkg >/dev/null 2>&1 || fail "Este script de demonstração automática requer Ubuntu ou Kali/Debian."
ruby -e 'require "sinatra/base"; require "sequel"; require "sqlite3"; require "bcrypt"' >/dev/null 2>&1 || \
  fail "Faltam bibliotecas do projecto. Executa primeiro ./scripts/setup.sh"

if command -v ss >/dev/null 2>&1 && ss -lnt | grep -qE '127\.0\.0\.1:9293|\*:9293|0\.0\.0\.0:9293'; then
  fail "A porta local 9293 já está ocupada. Fecha o serviço que a está a usar e tenta novamente."
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/correio-ulan-demo.XXXXXX")"
PUMA_PID=""
cleanup() {
  if [ -n "$PUMA_PID" ] && kill -0 "$PUMA_PID" 2>/dev/null; then
    kill "$PUMA_PID" 2>/dev/null || true
    wait "$PUMA_PID" 2>/dev/null || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

if command -v cloudflared >/dev/null 2>&1; then
  CLOUDFLARED="$(command -v cloudflared)"
else
  ARCH="$(dpkg --print-architecture)"
  case "$ARCH" in
    amd64|arm64|armhf) ;;
    *) fail "A arquitectura '$ARCH' não é suportada pelo instalador automático do cloudflared." ;;
  esac
  printf 'A descarregar o cloudflared oficial para esta demonstração...\n'
  if ! curl -fL --retry 3 --connect-timeout 20 \
    "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${ARCH}.deb" \
    -o "$TMP_DIR/cloudflared.deb"; then
    fail "Não foi possível descarregar cloudflared. Verifica a Internet e tenta novamente."
  fi
  dpkg-deb -x "$TMP_DIR/cloudflared.deb" "$TMP_DIR/cloudflared"
  CLOUDFLARED="$TMP_DIR/cloudflared/usr/bin/cloudflared"
  [ -x "$CLOUDFLARED" ] || fail "O pacote descarregado não contém o executável cloudflared esperado."
fi

export CORREIO_DEMO_ACCESS_CODE="$(ruby -rsecurerandom -e 'print SecureRandom.hex(8)')"
export SESSION_SECRET="$(ruby -rsecurerandom -e 'print SecureRandom.hex(64)')"
if ! rake db:migrate; then
  fail "Não foi possível preparar a base de dados. Executa ./scripts/setup.sh e volta a tentar."
fi

printf '\nA iniciar um servidor privado apenas para este túnel...\n'
puma --bind tcp://127.0.0.1:9293 config.ru >"$TMP_DIR/puma.log" 2>&1 &
PUMA_PID=$!
ready=0
for _ in $(seq 1 30); do
  if curl --silent --fail http://127.0.0.1:9293/demo-access >/dev/null; then
    ready=1
    break
  fi
  if ! kill -0 "$PUMA_PID" 2>/dev/null; then
    cat "$TMP_DIR/puma.log" >&2
    fail "O servidor Ruby não conseguiu iniciar. A saída acima mostra o erro."
  fi
  sleep 1
done
if [ "$ready" -ne 1 ]; then
  cat "$TMP_DIR/puma.log" >&2
  fail "O servidor não respondeu na porta 9293. A saída acima mostra o erro."
fi

printf '\n================================================================\n'
printf 'Código de acesso para o colega e o professor: %s\n' "$CORREIO_DEMO_ACCESS_CODE"
printf 'Partilha o endereço trycloudflare.com e este código em separado.\n'
printf 'A demonstração termina quando parares este comando com Ctrl+C.\n'
printf '================================================================\n\n'
"$CLOUDFLARED" tunnel --no-autoupdate --url http://127.0.0.1:9293
