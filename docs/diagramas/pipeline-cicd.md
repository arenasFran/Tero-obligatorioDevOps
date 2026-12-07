# Diagrama del pipeline CI/CD

```mermaid
flowchart LR
    feature[Feature branch] --> pr[Pull Request a main]

    subgraph CI[Workflow de build y calidad]
        quality[Semgrep]
        deps[Trivy filesystem\nSCA]
        secrets[Gitleaks]
        tests[Build + Newman\nintegración]
        images[Build + Trivy\nimágenes]
    end

    pr --> quality
    pr --> deps
    pr --> secrets
    pr --> tests
    tests --> images

    quality --> gate{Quality gates}
    deps --> gate
    secrets --> gate
    images --> gate

    gate -->|Aprobación requerida| merge[Merge a main]
    merge --> publish[Publicar imágenes GHCR\ntag SHA]

    publish --> deploy[Workflow deploy-environments]
    deploy --> gate2{Gate de promoción}
    gate2 --> dev[Terraform + smoke test\nDev]
    dev --> test[Terraform + smoke test\nTest]
    test --> tag[Tag v* sobre main]
    tag --> prod[Terraform + smoke test\nProd]

    manual[Despliegue manual\nAWS Academy] -. alternativa por OIDC bloqueado .-> dev
    manual -.-> test

    registry[(GHCR)] -. mismo SHA .-> dev
    registry -. mismo SHA .-> test
    registry -. mismo SHA .-> prod
```

## Controles

- El pull request no se puede mergear sin revisión y checks requeridos.
- Semgrep bloquea hallazgos de calidad y seguridad estática.
- Trivy bloquea vulnerabilidades `HIGH`/`CRITICAL` según el gate definido.
- Gitleaks bloquea secretos expuestos.
- Newman verifica integración entre microservicios.
- Las imágenes se escanean antes de publicarse.
- Se promueve el mismo SHA entre ambientes.
- Después de aplicar Terraform se ejecuta un segundo plan para detectar drift.
- OIDC está preparado para una cuenta AWS real; AWS Academy requiere el
  procedimiento manual documentado en `infra/guia-despliegue.md`.
