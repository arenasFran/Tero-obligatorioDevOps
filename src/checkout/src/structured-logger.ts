import type { LoggerService } from '@nestjs/common';

type StructuredLogLevel = 'debug' | 'error' | 'info' | 'verbose' | 'warn';

export function logStructured(
  level: StructuredLogLevel,
  message: string,
  fields: Record<string, unknown> = {},
): void {
  process.stdout.write(`${JSON.stringify({
    timestamp: new Date().toISOString(),
    level,
    service: 'checkout',
    message,
    ...fields,
  })}\n`);
}

export class StructuredLogger implements LoggerService {
  log(message: any, ...optionalParams: any[]): void {
    this.write('info', message, optionalParams);
  }

  error(message: any, ...optionalParams: any[]): void {
    this.write('error', message, optionalParams);
  }

  warn(message: any, ...optionalParams: any[]): void {
    this.write('warn', message, optionalParams);
  }

  debug(message: any, ...optionalParams: any[]): void {
    this.write('debug', message, optionalParams);
  }

  verbose(message: any, ...optionalParams: any[]): void {
    this.write('verbose', message, optionalParams);
  }

  fatal(message: any, ...optionalParams: any[]): void {
    this.write('error', message, optionalParams);
  }

  private write(level: StructuredLogLevel, message: unknown, optionalParams: unknown[]): void {
    const fields: Record<string, unknown> = {};
    const context = optionalParams[optionalParams.length - 1];
    if (typeof context === 'string') {
      fields.context = context;
    }
    if (level === 'error' && typeof optionalParams[0] === 'string' && optionalParams[0] !== context) {
      fields.stack = optionalParams[0];
    }

    if (message instanceof Error) {
      fields.error = { name: message.name, stack: message.stack };
      logStructured(level, message.message, fields);
      return;
    }

    logStructured(level, typeof message === 'string' ? message : String(message), fields);
  }
}
