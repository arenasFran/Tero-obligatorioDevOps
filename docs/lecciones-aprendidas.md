# Lecciones aprendidas

## Infraestructura y restricciones del entorno

AWS Academy impuso restricciones que afectaron el diseño final. No fue posible
utilizar OIDC desde GitHub Actions ni crear algunos recursos IAM y Cloud Map.
Como resultado, el despliegue se dejó preparado como código, pero se aplicó
manualmente con credenciales temporales. Para el descubrimiento interno se
utilizó un ALB interno en lugar de Cloud Map.

La principal lección fue validar las capacidades y permisos de la cuenta antes
de cerrar la arquitectura. Esto evita diseñar una solución que después no se
pueda aplicar en el entorno disponible.

## Infraestructura como código

Terraform permitió reutilizar los mismos módulos para `dev`, `test` y `prod`,
manteniendo separados los valores específicos de cada ambiente. El estado
remoto en S3 y el uso de planes de Terraform hicieron más seguro revisar los
cambios antes de aplicarlos.

También aprendimos que el tag de imagen debe estar alineado con el SHA exacto
del commit publicado en GHCR. Si el tag no se actualiza, Terraform puede
desplegar una versión anterior aunque el código del repositorio esté actualizado.

## Observabilidad

La observabilidad fue más útil cuando se diseñó junto con la infraestructura y
no como una tarea posterior. CloudWatch permitió centralizar logs JSON, mostrar
métricas del ALB y ECS, configurar alarmas y conectar los cambios de estado con
EventBridge y Lambda.

La evidencia operativa también fue importante: no alcanza con declarar un
dashboard o una alarma en Terraform; hay que aplicarlos, probarlos y guardar
los resultados junto con un procedimiento de diagnóstico y respuesta.

## Seguridad y secretos

Separar los secretos del código evitó exponer credenciales en el repositorio.
Las contraseñas se generaron con Terraform y se almacenaron en Secrets Manager,
mientras que los servicios las recibieron en tiempo de ejecución.

Las restricciones de AWS Academy obligaron a utilizar claves administradas por
AWS en algunos servicios, en lugar de crear CMKs propias. Esa limitación quedó
documentada como una decisión del entorno y no como una omisión accidental.

## Costos y operación

RDS, ElastiCache, ALB y ECS pueden consumir rápidamente los créditos de AWS
Academy. Por eso se aplicó y verificó `dev` para obtener evidencia real y luego
se ejecutó `terraform destroy`. En una cuenta de producción se necesitarían
más tareas por servicio, HTTPS, rotación de secretos y políticas de backup más
completas.

## Proceso de trabajo

El uso de GitHub Flow, Pull Requests, quality gates y un Kanban permitió dividir
el trabajo en cambios pequeños y trazables. La documentación de decisiones,
diagramas y evidencias facilitó explicar no solo qué se implementó, sino
también por qué se eligió cada alternativa.

Como mejora futura, conviene incorporar las evidencias y revisiones técnicas
al proceso desde el comienzo, en lugar de reunirlas al final del proyecto.
