# Diagrama de arquitectura

```mermaid
flowchart TB
    internet((Internet))

    subgraph AWS[Cuenta AWS / región us-east-1]
        subgraph VPC[VPC Tero]
            publicALB[ALB público\n:80 / :8081]
            internalALB[ALB interno\n:8082 - :8085]

            subgraph ECS[ECS Fargate]
                ui[UI]
                admin[Admin]
                catalog[Catalog]
                carts[Carts]
                orders[Orders]
                checkout[Checkout]
            end

            rds[(RDS PostgreSQL 16\norders / catalogdb / cartdb)]
            redis[(ElastiCache Redis)]
            secrets[Secrets Manager]
        end

        subgraph Observability[Observabilidad]
            cwlogs[CloudWatch Logs]
            insights[Container Insights]
            dashboard[CloudWatch Dashboard]
            alarms[CloudWatch Alarms]
            events[EventBridge]
            lambda[Lambda alarm-handler]
        end
    end

    internet --> publicALB
    publicALB -->|80| ui
    publicALB -->|8081| admin

    ui -->|8082| internalALB
    ui -->|8083| internalALB
    ui -->|8084| internalALB
    ui -->|8085| internalALB

    internalALB --> catalog
    internalALB --> carts
    internalALB --> orders
    internalALB --> checkout

    catalog --> rds
    carts --> rds
    orders --> rds
    admin --> rds
    checkout --> redis

    secrets -. credenciales .-> ECS
    ECS -. logs .-> cwlogs
    ECS -. métricas .-> insights
    publicALB -. métricas .-> dashboard
    insights --> dashboard
    dashboard --> alarms
    alarms --> events
    events --> lambda
    lambda -. eventos JSON .-> cwlogs
```

## Decisiones representadas

- ECS Fargate ejecuta los seis microservicios sin administrar servidores.
- El ALB público expone UI y Admin.
- El ALB interno reemplaza Cloud Map, bloqueado por AWS Academy.
- RDS administra PostgreSQL y ElastiCache administra Redis.
- Secrets Manager entrega credenciales a las tareas.
- CloudWatch centraliza logs, métricas, dashboard y alarmas.
- EventBridge invoca la Lambda cuando una alarma entra en `ALARM`.
