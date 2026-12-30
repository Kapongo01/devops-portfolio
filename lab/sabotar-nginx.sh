#!/usr/bin/env bash
# sabotar-nginx.sh — avaria o Nginx de forma aleatória (SÓ para laboratório!)
# Uso: sudo ./sabotar-nginx.sh            → avaria aleatória
#      sudo ./sabotar-nginx.sh 3          → força a avaria nº 3
#      sudo ./sabotar-nginx.sh --revelar  → mostra qual foi (só depois de resolveres!)
#      sudo ./sabotar-nginx.sh --repor    → desfaz tudo (último recurso)
set -euo pipefail
MARCA=/root/.sabotagem
INDEX=/var/www/html/index.nginx-debian.html

[[ $EUID -eq 0 ]] || { echo "Corre com sudo." >&2; exit 1; }

repor() {
  rm -f /etc/nginx/conf.d/00-cache.conf
  systemctl stop intruso 2>/dev/null || true
  [[ -f $INDEX ]] && chmod 644 "$INDEX"
  systemctl enable --now nginx >/dev/null 2>&1 || true
  rm -f "$MARCA"
  echo "Tudo reposto."
}

case "${1:-}" in
  --revelar) cat "$MARCA" 2>/dev/null || echo "Não há sabotagem activa."; exit 0 ;;
  --repor)   repor; exit 0 ;;
esac

if [[ -f $MARCA ]]; then
  echo "Já há uma sabotagem activa. Resolve-a primeiro (ou usa --repor)." >&2
  exit 1
fi

if [[ "${1:-}" =~ ^[1-4]$ ]]; then n=$1; else n=$((RANDOM % 4 + 1)); fi

case $n in
  1) printf 'proxy_cache_path /tmp/cache levels=1:2 keys_zone=cache:10m\n' > /etc/nginx/conf.d/00-cache.conf
     systemctl restart nginx 2>/dev/null || true
     echo "1 — configuração inválida: falta ';' em /etc/nginx/conf.d/00-cache.conf" > "$MARCA" ;;
  2) systemctl disable --now nginx >/dev/null 2>&1
     echo "2 — serviço parado e desactivado (não arrancaria no boot)" > "$MARCA" ;;
  3) systemctl stop nginx
     mkdir -p /tmp/intruso && echo '<h1>Em manutencao</h1>' > /tmp/intruso/index.html
     systemd-run --unit=intruso --quiet python3 -m http.server 80 --directory /tmp/intruso
     echo "3 — porta 80 ocupada por outro processo (unidade 'intruso', python http.server)" > "$MARCA" ;;
  4) chmod 000 "$INDEX"
     echo "4 — permissões: index sem leitura para www-data (403 Forbidden)" > "$MARCA" ;;
esac

echo "💥 Sabotagem aplicada. Boa sorte!"
