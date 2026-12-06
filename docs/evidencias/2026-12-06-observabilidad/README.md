# Evidencia operativa de observabilidad — 2026-12-06

## Ambiente

- Ambiente: `dev`
- Región: `us-east-1`
- Dashboard: `tero-dev-operations`
- Lambda: `tero-dev-alarm-handler`
- Regla EventBridge: `tero-dev-alarm-state-change`

## Verificaciones realizadas

1. Se aplicó `infra/envs/dev` con Terraform: 68 recursos creados.
2. El smoke test recorrió tienda, panel, catálogo, carrito, checkout y órdenes.
3. Se consultó la definición real del dashboard en CloudWatch (`dashboard.json`).
4. Se verificaron las dos alarmas antes y después de la prueba (`alarms-before.txt` y `alarms-after.txt`).
5. Se forzaron transiciones controladas a `ALARM` en:
   - `tero-dev-alb-5xx`
   - `tero-dev-ui-cpu`
6. EventBridge entregó ambos eventos a Lambda y la función los registró como JSON
   en CloudWatch Logs (`lambda-alarm-events.txt`).
7. Las alarmas se devolvieron a `OK` al finalizar.

## Resultado

- Dashboard creado correctamente.
- Las dos alarmas operativas.
- Lambda activa y recibiendo eventos.
- Logs estructurados visibles.
- Smoke test completo: `OK`.

## Reproducción

```bash
cd infra/envs/dev
terraform apply -var-file=dev.tfvars

aws cloudwatch get-dashboard \
  --dashboard-name tero-dev-operations \
  --query DashboardBody --output text

./infra/scripts/smoke-test.sh dev
```

Las pruebas se realizaron en una cuenta AWS Academy temporal. Después de tomar
la evidencia se ejecutó `terraform destroy -var-file=dev.tfvars` para evitar
consumo de créditos.
