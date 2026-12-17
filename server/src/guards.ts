import { CanActivate, ExecutionContext, ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { createHash, timingSafeEqual } from 'crypto';
import { DbService } from './db.service';

@Injectable()
export class JwtGuard implements CanActivate {
  constructor(private jwt: JwtService, private db: DbService) {}

  async canActivate(ctx: ExecutionContext) {
    const req = ctx.switchToHttp().getRequest();
    const h: string = req.headers.authorization || '';
    const token = h.startsWith('Bearer ') ? h.slice(7) : null;
    if (!token) throw new UnauthorizedException();
    try {
      req.userId = (await this.jwt.verifyAsync(token)).sub;
    } catch {
      throw new UnauthorizedException();
    }
    const u = await this.db.query('select status from users where id=$1', [req.userId]);
    if (u.rows[0]?.status !== 'active') throw new ForbiddenException('account blocked');
    return true;
  }
}

@Injectable()
export class AdminGuard implements CanActivate {
  canActivate(ctx: ExecutionContext) {
    const configured = process.env.ADMIN_API_KEY || '';
    if (configured.length < 32) throw new ForbiddenException('admin access is not configured');
    const key = String(ctx.switchToHttp().getRequest().headers['x-admin-key'] || '');
    const a = createHash('sha256').update(key).digest();
    const b = createHash('sha256').update(configured).digest();
    if (!timingSafeEqual(a, b)) throw new ForbiddenException();
    return true;
  }
}
