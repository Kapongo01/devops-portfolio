#!/usr/bin/env bash
# analisar-logs.sh v1 — resumo de um access.log do Nginx
# Uso: ./analisar-logs.sh [ficheiro]     (padrão: /var/log/nginx/access.log)
#      TOP=5 ./analisar-logs.sh ficheiro  (muda o tamanho dos "tops")
set -euo pipefail

LOG="${1:-/var/log/nginx/access.log}"            # 1.º argumento, ou o log do Nginx por defeito
TOP="${TOP:-10}"                                  # variável de ambiente, ou 10 por defeito

if [[ ! -r "$LOG" ]]; then                        # -r = o ficheiro existe e pode ser lido
  echo "Erro: não consigo ler '$LOG'" >&2         # >&2 = mensagem de erro vai para stderr
  exit 1
fi

echo "=== Análise de $LOG ==="
echo "Total de pedidos: $(wc -l < "$LOG")"
echo

echo "--- Top $TOP IPs ---"
awk '{print $1}' "$LOG" | sort | uniq -c | sort -rn | head -n "$TOP"
echo

echo "--- Pedidos por código HTTP ---"
awk '{print $9}' "$LOG" | sort | uniq -c | sort -rn
echo

echo "--- Erros 5xx: $(awk '$9 ~ /^5/' "$LOG" | wc -l) ---"
awk '$9 ~ /^5/ {print $9, $7}' "$LOG" | sort | uniq -c | sort -rn | head -n "$TOP"
echo

echo "--- Top $TOP rotas mais lentas (tempo médio em s | nº pedidos | rota) ---"
awk '$NF ~ /^[0-9.]+$/ { soma[$7] += $NF; n[$7]++ }
     END { for (r in soma) printf "%.3f  %5d  %s\n", soma[r] / n[r], n[r], r }' "$LOG" \
  | sort -rn | head -n "$TOP"
echo

echo "--- IPs com tentativas a rotas sensíveis ---"
grep -E '"(GET|POST) /(\.env|wp-login\.php|phpmyadmin)' "$LOG" \
  | awk '{print $1}' | sort | uniq -c | sort -rn | head -n "$TOP" || true
