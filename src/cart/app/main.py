import logging
import time

from fastapi import FastAPI
from prometheus_fastapi_instrumentator import Instrumentator
from app.config import settings
from app.router import router
from app.structured_logging import configure_structured_logging

configure_structured_logging()
app = FastAPI(title="Cart Service")
logger = logging.getLogger("carts")


@app.middleware("http")
async def structured_request_logging(request, call_next):
    started_at = time.perf_counter()
    try:
        response = await call_next(request)
    except Exception:
        route = request.scope.get("route")
        path = getattr(route, "path", request.url.path)
        logger.exception(
            "http_request_failed",
            extra={
                "structured_fields": {
                    "method": request.method,
                    "path": path,
                    "status_code": 500,
                    "duration_ms": round((time.perf_counter() - started_at) * 1000, 2),
                }
            },
        )
        raise

    route = request.scope.get("route")
    path = getattr(route, "path", request.url.path)
    logger.info(
        "http_request",
        extra={
            "structured_fields": {
                "method": request.method,
                "path": path,
                "status_code": response.status_code,
                "duration_ms": round((time.perf_counter() - started_at) * 1000, 2),
            }
        },
    )
    return response


@app.on_event("startup")
def startup():
    if settings.cart_persistence_provider == "postgres":
        from app.postgres_service import PostgresCartService
        app.state.cart_service = PostgresCartService()
    else:
        from app.service import InMemoryCartService
        app.state.cart_service = InMemoryCartService()


@app.get("/topology")
def topology():
    return {"provider": settings.cart_persistence_provider}


@app.get("/health")
def health():
    return {"status": "UP"}


app.include_router(router)
Instrumentator().instrument(app).expose(app, endpoint="/metrics")
