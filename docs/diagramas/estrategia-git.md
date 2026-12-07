# Diagrama de estrategia Git

```mermaid
gitGraph
    commit id: "inicio"
    branch feature
    checkout feature
    commit id: "cambio"
    commit id: "tests y documentación"
    checkout main
    merge feature tag: "PR aprobada"
    commit id: "main desplegable"
    branch release-tag
    checkout release-tag
    commit id: "versión aprobada"
    checkout main
```

## Reglas

1. `main` es la única rama permanente.
2. Cada tarea se trabaja en una rama corta `feature/`, `fix/` o `docs/`.
3. Todo cambio entra mediante Pull Request.
4. Cada Pull Request requiere aprobación de otro integrante.
5. Los checks de CI deben pasar antes del merge.
6. Dev y Test se despliegan desde `main`.
7. Prod se promociona mediante un tag `v*` sobre un commit que pasó Test.
8. Las ramas se eliminan después del merge.

## Justificación

Se eligió GitHub Flow porque el equipo es pequeño, existe un único repositorio y
no hace falta mantener ramas permanentes por ambiente. Dev, Test y Prod son
ambientes de despliegue, no ramas Git independientes.
