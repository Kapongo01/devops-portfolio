#!/usr/bin/env bash
# Gera um access.log de amostra (formato "combined" do Nginx + tempo de resposta no fim)
# Uso: ./gerar-log-amostra.sh [ficheiro] [linhas]
set -euo pipefail
export LC_ALL=C                                   # meses em inglês (Dec), como no Nginx

saida="${1:-amostra-access.log}"
linhas="${2:-2000}"

# IPs repetidos aparecem mais vezes (simulam clientes "pesados")
ips=(41.63.10.5 41.63.10.5 41.63.10.5 102.218.4.20 102.218.4.20 197.149.8.33 \
     105.172.1.9 154.73.2.14 129.122.5.7 41.223.156.2 185.220.101.4 185.220.101.4)
rotas=("/" "/" "/" "/api/produtos" "/api/produtos" "/api/encomendas" "/login" \
       "/admin" "/relatorios/exportar" "/wp-login.php" "/.env")
metodos=(GET GET GET POST)
agentes=("Mozilla/5.0 (Windows NT 10.0; Win64; x64)" "Mozilla/5.0 (Linux; Android 14)" \
         "curl/8.5.0" "python-requests/2.31")

inicio=$(date -d "today 00:00" +%s)               # meia-noite de hoje, em segundos (epoch)

for ((i = 0; i < linhas; i++)); do
  ip=${ips[RANDOM % ${#ips[@]}]}                  # elemento aleatório de cada lista
  rota=${rotas[RANDOM % ${#rotas[@]}]}
  metodo=${metodos[RANDOM % ${#metodos[@]}]}
  agente=${agentes[RANDOM % ${#agentes[@]}]}

  r=$((RANDOM % 100))                             # código HTTP com probabilidades diferentes
  if   (( r < 80 )); then status=200
  elif (( r < 88 )); then status=404
  elif (( r < 93 )); then status=302
  elif (( r < 97 )); then status=500
  else                    status=502
  fi
  case "$rota" in /wp-login.php|/.env) status=404 ;; esac   # rotas de ataque dão sempre 404

  ms=$((RANDOM % 300 + 5))                        # tempo normal: 5–305 ms
  [[ "$rota" == "/relatorios/exportar" ]] && ms=$((RANDOM % 4000 + 1500))   # rota lenta
  [[ "$rota" == "/api/encomendas" ]]      && ms=$((RANDOM % 900 + 200))     # rota média
  tempo=$(printf '%d.%03d' $((ms / 1000)) $((ms % 1000)))

  ts=$((inicio + i * 43))                         # um pedido a cada 43 s → ~1 dia
  bytes=$((RANDOM % 5000 + 200))

  printf '%s - - [%(%d/%b/%Y:%H:%M:%S %z)T] "%s %s HTTP/1.1" %d %d "-" "%s" %s\n' \
    "$ip" "$ts" "$metodo" "$rota" "$status" "$bytes" "$agente" "$tempo"
done > "$saida"

echo "Gerado: $saida ($linhas linhas)"
