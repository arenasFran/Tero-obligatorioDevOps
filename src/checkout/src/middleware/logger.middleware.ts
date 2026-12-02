import { Injectable, NestMiddleware } from '@nestjs/common';
import { Request, Response, NextFunction } from 'express';
import { logStructured } from '../structured-logger';

@Injectable()
export class LoggerMiddleware implements NestMiddleware {
  use(request: Request, response: Response, next: NextFunction) {
    const startAt = process.hrtime();

    response.on('finish', () => {
      const { statusCode } = response;
      const contentLength = response.get('content-length');
      const diff = process.hrtime(startAt);
      logStructured(statusCode >= 500 ? 'error' : 'info', 'http_request', {
        method: request.method,
        path: request.baseUrl + (request.route?.path ?? request.path),
        status_code: statusCode,
        duration_ms: Math.round((diff[0] * 1e3 + diff[1] * 1e-6) * 100) / 100,
        content_length: contentLength ? Number(contentLength) : undefined,
      });
    });

    next();
  }
}
