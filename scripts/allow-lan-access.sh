#!/usr/bin/env bash
set -Eeuo pipefail

if ! command -v ufw >/dev/null 2>&1; then
  echo "UFW não está instalado; nenhuma regra de firewall foi alterada."
  exit 0
fi
if [ "$(id -u)" -eq 0 ]; then
  SUDO=()
elif command -v sudo >/dev/null 2>&1; then
  SUDO=(sudo)
else
  echo "Não foi possível verificar o firewall sem sudo; o servidor vai iniciar mesmo assim." >&2
  exit 0
fi

if ! "${SUDO[@]}" env LC_ALL=C ufw status 2>/dev/null | grep -q '^Status: active'; then
  echo "UFW está inactivo; nenhuma regra de firewall foi alterada."
  exit 0
fi

if ! command -v ip >/dev/null 2>&1; then
  echo "UFW está activo, mas não encontrei o comando ip para identificar a rede local." >&2
  echo "O servidor vai iniciar; se outros dispositivos não ligarem, será preciso permitir TCP/9292 na rede local." >&2
  exit 0
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
lan_ip="$("$ROOT_DIR/scripts/lan-ip.sh")"
network_details="$(ip -o -4 addr show scope global 2>/dev/null | awk -v address="$lan_ip" '{split($4, parts, "/"); if (parts[1] == address) {print $2, $4; exit}}' || true)"
interface="${network_details%% *}"
lan_cidr="${network_details#* }"
if [ -z "$lan_ip" ] || [ -z "$interface" ] || [ -z "$lan_cidr" ]; then
  echo "Não consegui identificar a rede local para a regra do UFW." >&2
  echo "O servidor vai iniciar; se outros dispositivos não ligarem, será preciso permitir TCP/9292 na rede local." >&2
  exit 0
fi

lan_network="$(python3 - "$lan_cidr" <<'PY'
import ipaddress
import sys
try:
    network = ipaddress.ip_interface(sys.argv[1]).network
    if network.is_private:
        print(network)
except ValueError:
    pass
PY
)"
if [ -z "$lan_network" ]; then
  echo "A rede encontrada ($lan_cidr) não é uma rede privada; não vou abrir a firewall automaticamente." >&2
  exit 0
fi

if "${SUDO[@]}" env LC_ALL=C ufw status | grep -F "$lan_network" | grep -q '9292/tcp'; then
  echo "A firewall já permite o Correio ULAN na rede $lan_network."
else
  "${SUDO[@]}" ufw allow from "$lan_network" to any port 9292 proto tcp comment 'Correio ULAN na rede local'
  echo "A firewall permite o Correio ULAN apenas na rede local $lan_network."
fi
