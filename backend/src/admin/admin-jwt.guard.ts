import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';

interface AdminTokenPayload {
  sub: string;
  email: string;
  role: string;
}

type RequestWithAdmin = Request & { admin?: AdminTokenPayload };

@Injectable()
export class AdminJwtGuard implements CanActivate {
  constructor(private readonly jwtService: JwtService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<RequestWithAdmin>();
    const authorization = request.headers.authorization;
    const token = authorization?.startsWith('Bearer ')
      ? authorization.slice('Bearer '.length)
      : undefined;

    if (!token) {
      throw new UnauthorizedException(
        'An administrator access token is required.',
      );
    }

    try {
      const payload =
        await this.jwtService.verifyAsync<AdminTokenPayload>(token);
      if (payload.role !== 'admin') {
        throw new ForbiddenException('Administrator access is required.');
      }
      request.admin = payload;
      return true;
    } catch (error) {
      if (error instanceof ForbiddenException) {
        throw error;
      }
      throw new UnauthorizedException(
        'The administrator access token is invalid or expired.',
      );
    }
  }
}
