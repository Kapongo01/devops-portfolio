
## Incidente 1 — 29/12/2026 16:13
- **Sintoma:** `curl -I http://localhost` → `curl: (7) Couldn't connect` (recusa imediata).
- **Diagnóstico:**
  - `systemctl status nginx` → `failed (Result: exit-code)`; `ExecStartPre=nginx -t` com `status=1/FAILURE`.
  - `systemctl is-enabled nginx` → `enabled` (descarta serviço desactivado).
  - `sudo nginx -t` → `[emerg] unexpected end of file, expecting ";"` em `/etc/nginx/conf.d/00-cache.conf:2`.
  - `cat -n` → directiva `proxy_cache_path` sem `;` no fim.
- **Causa:** configuração inválida — falta de `;` numa directiva nova de cache.
- **Correcção:** `sudo sed -i 's/10m$/10m;/' /etc/nginx/conf.d/00-cache.conf` + `sudo nginx -t && sudo systemctl start nginx`.
- **Validação:** `nginx -t` ok; serviço `active (running)`; `curl -I` → `200 OK`, `Server: nginx`; apareceu o processo `cache manager` (cache activa).
- **Prevenção:** testar sempre com `nginx -t` antes de `reload`/`restart`; aplicar alterações de configuração com `nginx -t && systemctl reload nginx`.
- **Observação:** o journal não tinha as entradas do incidente (journal rodado após reinício do WSL) — o diagnóstico fez-se pelo `status` e pelo `nginx -t`.

## Incidente 2 — 29/12/2026 17:36
- **Sintoma:** `curl -I http://localhost` → `HTTP/1.1 403 Forbidden` (o Nginx responde, mas recusa servir a página).
- **Diagnóstico:**
  - `systemctl status nginx` → `active (running)` — o serviço estava bem.
  - `sudo tail /var/log/nginx/error.log` → `open() ".../index.nginx-debian.html" failed (13: Permission denied)`, registado por um worker (`www-data`).
  - `ls -l /var/www/html/` → ficheiro com permissões `----------` (000).
  - `namei -l <caminho>` → todas as pastas com `x` para outros; o problema estava só no ficheiro.
- **Causa:** o ficheiro index ficou sem permissão de leitura; o worker do Nginx (`www-data`, que conta como "outros") não o conseguia abrir.
- **Correcção:** `sudo chmod 644 /var/www/html/index.nginx-debian.html` (sem reiniciar o Nginx — as permissões são verificadas em cada pedido).
- **Validação:** `sudo -u www-data cat` lê o ficheiro; `curl -I` → `200 OK`, `Server: nginx`; sem erros novos no `error.log`.
- **Prevenção:** dar só a permissão necessária (644 em ficheiros públicos, nunca 777); repor permissões no fim de cada deploy.
- **Observações:**
  - "Serviço activo" não é o mesmo que "site a funcionar" — o `systemctl` dizia que estava tudo bem; a causa só aparecia no `error.log`.
  - 403 = existe mas é recusado; 404 = não existe.
  - O `error.log` foi rodado durante a noite (logrotate) — a linha do incidente ficou em `error.log.1`.

## Incidente 3 — 30/12/2026 11:11
- **Sintoma:** `curl -I http://localhost` → `curl: (7) Couldn't connect` (recusa imediata).
- **Diagnóstico:**
  - `systemctl status nginx` → `inactive (dead)`; journal com `Stopping` → `Stopped` (paragem limpa, sem erro).
  - `systemctl is-enabled nginx` → `disabled`.
  - `sudo nginx -t` → configuração válida (descarta avaria de configuração).
- **Causa:** serviço parado e desactivado — não estava a correr nem arrancaria no boot.
- **Correcção:** `sudo systemctl enable --now nginx` (activa no boot + arranca já).
- **Validação:** `is-enabled` → `enabled`; `is-active` → `active`; symlink em `/etc/systemd/system/multi-user.target.wants/nginx.service`; `curl -I` → `200 OK`, `Server: nginx`.
- **Prevenção:** depois de uma intervenção, confirmar sempre `is-enabled` e `is-active`; um `start`/`restart` sozinho deixaria o site a cair no próximo reinício.
- **Observações:**
  - `inactive (dead)` = parado de propósito; `failed` = tentou arrancar e deu erro.
  - `reload` não funciona num serviço parado.

## Incidente 4 — 30/12/2026 11:35
- **Sintoma:** `curl -I http://localhost` → `200 OK`, mas com `Server: SimpleHTTP/0.6 Python/3.12.3` e `HTTP/1.0` — o site respondia, mas com outra página ("Em manutenção").
- **Diagnóstico:**
  - `sudo nginx -t` → configuração válida; `is-enabled` → `enabled`.
  - `systemctl status nginx` → `inactive (dead)`; `is-active` → `inactive`.
  - `sudo ss -tlpn | grep ':80'` → porta 80 ocupada por `python3` (PID 116542).
  - `systemctl start nginx` → falhou: `bind() to 0.0.0.0:80 failed (98: Address already in use)`.
- **Causa:** outro processo (unidade `intruso`, `python3 -m http.server 80`) ocupou a porta 80 enquanto o Nginx estava parado.
- **Correcção:** `sudo systemctl stop intruso` (parar o serviço, não só o processo) + `sudo systemctl start nginx`.
- **Validação:** `is-active` → `active`; `ss` → processos `nginx` em `0.0.0.0:80` e `[::]:80`; `curl -I` → `200 OK`, `Server: nginx/1.24.0`.
- **Prevenção:** monitorização que verifique o código **e** o cabeçalho `Server:` (ou o conteúdo da página); um `200 OK` sozinho não prova que é o serviço certo.
- **Observações:**
  - Repetir `systemctl start` não resolve enquanto a causa (porta ocupada) se mantiver.
  - Se o intruso pertencer a um serviço com `Restart=always`, um `kill` ao processo não chega — pára-se a unidade.
