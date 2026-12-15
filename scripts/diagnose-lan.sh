#!/usr/bin/env bash
set -u
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

lan_ip="$(scripts/lan-ip.sh 2>/dev/null || true)"
printf 'Diagnóstico do Correio ULAN\n'
printf 'IP LAN detectado: %s\n' "${lan_ip:-não detectado}"

if command -v ss >/dev/null 2>&1; then
  if ss -lnt 2>/dev/null | awk '$4 ~ /:9292$/ {found=1} END {exit !found}'; then
    echo 'Porta 9292: Puma está a escutar.'
  else
    echo 'Porta 9292: sem servidor a escutar. Inicia com ./scripts/run.sh.'
    exit 1
  fi
else
  echo 'Não encontrei ss; não consegui confirmar a porta local.'
fi

check_url() {
  label="$1"
  url="$2"
  code="$(curl --noproxy '*' -sS --connect-timeout 3 --max-time 5 -o /dev/null -w '%{http_code}' "$url" 2>/dev/null || true)"
  if [ "$code" = '200' ]; then
    printf '%s: acessível (HTTP 200)\n' "$label"
    return 0
  fi
  printf '%s: sem resposta HTTP 200 (resultado: %s)\n' "$label" "${code:-sem ligação}"
  return 1
}

local_ok=0
check_url 'Acesso no próprio computador' 'http://127.0.0.1:9292/login' && local_ok=1
if [ "$local_ok" -eq 0 ]; then
  echo 'O servidor não responde nem localmente. Confirma se ./scripts/run.sh continua em execução.'
  exit 1
fi

if [ -n "$lan_ip" ]; then
  lan_ok=0
  check_url 'Acesso pelo IP LAN do próprio computador' "http://${lan_ip}:9292/login" && lan_ok=1
  if [ "$lan_ok" -eq 0 ]; then
    echo 'O problema está no endereço de rede ou numa regra de firewall deste computador.'
    if command -v ufw >/dev/null 2>&1; then
      echo 'Estado do UFW:'
      ufw status 2>&1 || true
    fi
    exit 1
  fi
fi

cat <<'INFO'

O servidor responde pelo próprio IP LAN. Se outro dispositivo ainda não ligar:
- confirma que está na mesma rede Wi-Fi (não numa rede Guest/Convidados);
- desliga VPN no dispositivo de teste;
- abre o endereço LAN impresso por ./scripts/run.sh usando http:// (não https://).
Se persistir, o router pode estar a bloquear a comunicação entre dispositivos (AP/client isolation).
INFO
