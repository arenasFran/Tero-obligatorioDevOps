# Runbook de observabilidad

Este procedimiento aplica al ambiente `dev` y sirve como respuesta básica ante
las dos alarmas de CloudWatch de Tero.

## Alarma `tero-dev-alb-5xx`

### Trigger

Se dispara cuando `HTTPCode_ELB_5XX_Count` del ALB público supera 5 durante dos
períodos consecutivos de 60 segundos.

### Diagnóstico

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$(aws elbv2 describe-target-groups \
    --names tero-dev-ui \
    --query 'TargetGroups[0].TargetGroupArn' --output text)"

aws ecs describe-services \
  --cluster tero-dev \
  --services ui admin catalog carts orders checkout \
  --query 'services[].{servicio:serviceName,corriendo:runningCount,deseadas:desiredCount,evento:events[0].message}'

aws logs tail /ecs/tero-dev/ui --since 15m --format short
aws logs tail /ecs/tero-dev/admin --since 15m --format short
```

### Respuesta

1. Identificar el target unhealthy y revisar sus logs.
2. Confirmar si el problema es de una tarea, de la aplicación o de una
   dependencia (RDS/Redis).
3. Si una tarea quedó trabada, iniciar un deployment controlado:

   ```bash
   aws ecs update-service \
     --cluster tero-dev \
     --service <servicio> \
     --force-new-deployment
   ```

4. Ejecutar `./infra/scripts/smoke-test.sh dev`.
5. Confirmar que la alarma vuelva a `OK` y que los targets estén `healthy`.

## Alarma `tero-dev-ui-cpu`

### Trigger

Se dispara cuando `CpuUtilized` del servicio ECS `ui` supera 80% durante tres
períodos consecutivos de 60 segundos.

### Diagnóstico

1. Revisar CPU y memoria del servicio en el dashboard
   `tero-dev-operations`.
2. Revisar el estado de las tareas:

   ```bash
   aws ecs describe-services \
     --cluster tero-dev \
     --services ui \
     --query 'services[0].{corriendo:runningCount,deseadas:desiredCount,eventos:events[0:3].message}'
   ```

3. Revisar los logs:

   ```bash
   aws logs tail /ecs/tero-dev/ui --since 15m --format short
   ```

### Respuesta

1. Determinar si el pico es una carga válida o un error/reintento.
2. Si es un problema transitorio, forzar un deployment:

   ```bash
   aws ecs update-service \
     --cluster tero-dev \
     --service ui \
     --force-new-deployment
   ```

3. En una cuenta con presupuesto de producción, aumentar `desired_count` o
   configurar autoscaling; en Academy se mantiene una tarea para controlar el
   costo.
4. Repetir el smoke test y confirmar que la métrica retorna al rango normal.

## Flujo serverless de las alertas

```text
CloudWatch Alarm → EventBridge → Lambda tero-dev-alarm-handler → CloudWatch Logs
```

La Lambda registra el nombre de la alarma, estado, motivo, estado anterior,
timestamp y ambiente en JSON. La prueba controlada del 2026-12-06 está en
`docs/evidencias/2026-12-06-observabilidad/`.
