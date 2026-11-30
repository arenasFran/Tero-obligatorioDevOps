# ADR 0005 — Autenticación OIDC para despliegues desde GitHub Actions

- **Estado:** aceptada
- **Fecha:** 2026-11-30

## Contexto

El workflow de GitHub Actions necesita autenticarse en AWS para ejecutar Terraform
en los ambientes Dev, Test y Prod. AWS Academy entrega credenciales temporales para
uso manual y no permite federar desde GitHub Actions. Guardar credenciales AWS
permanentes en GitHub no es una alternativa aceptable.

## Decisión

GitHub Actions usará OIDC para asumir un rol IAM de AWS con credenciales temporales.
Cada GitHub Environment (`Dev`, `Test` y `Prod`) tendrá su `AWS_ROLE_ARN`, y la
política de confianza de cada rol se limitará al repositorio y al ambiente
correspondiente. Los permisos del rol cubrirán el estado remoto de Terraform y los
recursos que administra ese ambiente.

No se almacenarán claves AWS de larga duración en GitHub. En AWS Academy, donde
OIDC no está disponible, los despliegues seguirán siendo manuales y no contarán
como ejecución automatizada del workflow.

## Alternativas consideradas

| Alternativa | Motivo de rechazo |
|---|---|
| Guardar claves AWS permanentes como secretos de GitHub | Mantiene credenciales de larga duración que pueden filtrarse y requieren rotación |
| Usar únicamente despliegues manuales | No permite automatizar ni verificar la promoción entre ambientes |
| Federar GitHub Actions mediante OIDC | Elegida: emite credenciales temporales sin guardar claves AWS en el repositorio ni en GitHub |

## Consecuencias

**Positivas**

- No hay claves AWS de larga duración en los secretos del repositorio.
- Cada ambiente asume un rol con confianza y permisos acotados.
- La autenticación automatizada no depende de credenciales manuales temporales.

**Costos y limitaciones**

- La cuenta AWS debe configurar el proveedor OIDC, los roles y sus políticas IAM.
- AWS Academy no permite esta federación; se mantiene el procedimiento manual para
  ese entorno y el workflow no puede verificarse allí.

## Verificación pendiente

En una cuenta compatible, verificar la asunción del rol desde cada GitHub
Environment y confirmar que las políticas IAM permiten únicamente las operaciones
requeridas. Esta validación no se ha ejecutado en AWS Academy.

## Referencias

- `.github/workflows/deploy-environments.yml`
- `infra/README.md`
- `infra/guia-despliegue.md`
- [ADR 0001 — Secretos fuera del repositorio](0001-secretos-fuera-del-repositorio.md)
