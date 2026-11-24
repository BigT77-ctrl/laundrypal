import { NestFactory } from '@nestjs/core';
import { AppModule, ObserveInstrument } from './app.module';
import * as winston from 'winston';
import { WinstonModule } from 'nest-winston';

async function bootstrap() {
  // Winston logger configuration
  const logFormat = process.env.LOG_FORMAT === 'json' 
    ? winston.format.json()
    : winston.format.combine(
        winston.format.timestamp(),
        winston.format.errors({ stack: true }),
        winston.format.simple()
      );

  const loggerInstance = winston.createLogger({
    level: process.env.LOG_LEVEL || 'info',
    format: logFormat,
    transports: [
      // Console output
      new winston.transports.Console({
        format: winston.format.combine(
          winston.format.colorize(),
          winston.format.timestamp({ format: 'YYYY-MM-DD HH:mm:ss' }),
          winston.format.printf(
            ({ timestamp, level, message, context, ...rest }) =>
              `[${timestamp}] [${level}] [${context || 'General'}] ${message} ${
                Object.keys(rest).length ? JSON.stringify(rest, null, 2) : ''
              }`
          )
        ),
      }),
      
      // Error log file (only errors)
      new winston.transports.File({
        filename: 'logs/error.log',
        level: 'error',
        format: logFormat,
        maxsize: 5242880, // 5MB
        maxFiles: 5,
      }),
      
      // Combined log file
      new winston.transports.File({
        filename: 'logs/combined.log',
        format: logFormat,
        maxsize: 5242880, // 5MB
        maxFiles: 10,
      }),
    ],
    exceptionHandlers: [
      new winston.transports.File({
        filename: 'logs/exceptions.log',
        format: logFormat,
        maxsize: 5242880,
        maxFiles: 5,
      }),
    ],
  });

  const app = await NestFactory.create(AppModule, {
    logger: WinstonModule.createLogger({ instance: loggerInstance }),
    instrument: ObserveInstrument,
  });

  // Health check endpoint
  app.getHttpAdapter().get('/health', (req, res) => {
    res.status(200).json({ 
      status: 'ok', 
      timestamp: new Date(),
      uptime: process.uptime(),
      environment: process.env.NODE_ENV,
    });
  });

  // Ready check endpoint
  app.getHttpAdapter().get('/ready', (req, res) => {
    res.status(200).json({ 
      ready: true,
      timestamp: new Date(),
    });
  });

  app.enableCors({
    origin: process.env.CORS_ORIGIN || true,
    methods: ['GET', 'PATCH', 'POST'],
    credentials: true,
  });

  const port = process.env.PORT || 3000;
  await app.listen(port);
  
  loggerInstance.info(`Admin backend running on port ${port}`, {
    context: 'Bootstrap',
    environment: process.env.NODE_ENV,
    port,
  });
}

void bootstrap();
