#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if ! command -v puma >/dev/null 2>&1; then
  echo "Ruby/Puma ainda não está instalado. Executa primeiro: ./scripts/setup.sh" >&2
  exit 1
fi
if ! ruby -e 'require "sinatra/base"; require "sequel"; require "sqlite3"; require "bcrypt"' >/dev/null 2>&1; then
  echo "Faltam bibliotecas do Correio ULAN. Executa: ./scripts/setup.sh" >&2
  exit 1
fi

rake db:seed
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
