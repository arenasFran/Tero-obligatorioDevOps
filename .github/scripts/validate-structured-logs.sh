#!/usr/bin/env bash
set -euo pipefail

services=(catalog carts orders checkout ui admin)

for service in "${services[@]}"; do
  logs="$(docker compose logs --no-log-prefix --no-color "$service")"
  count=0

  while IFS= read -r line; do
    [[ -z "$line" ]] && continue

    if ! jq -e --arg service "$service" '
      type == "object"
      and (.timestamp | type) == "string"
      and (.level | type) == "string"
      and .service == $service
      and (.message | type) == "string"
    ' <<<"$line" >/dev/null; then
      echo "Log no estructurado en el servicio ${service}: ${line}" >&2
      exit 1
    fi

    if jq -e '.message == "http_request"' <<<"$line" >/dev/null &&
      ! jq -e '
        (.method | type) == "string"
        and (.path | type) == "string"
        and (.status_code | type) == "number"
        and (.duration_ms | type) == "number"
      ' <<<"$line" >/dev/null; then
      echo "Log HTTP sin campos estructurados en el servicio ${service}: ${line}" >&2
      exit 1
    fi

    count=$((count + 1))
  done <<<"$logs"

  if [[ "$count" -eq 0 ]]; then
    echo "El servicio ${service} no emitió logs para validar." >&2
    exit 1
  fi

  echo "Logs JSON validados: ${service} (${count} líneas)"
done
