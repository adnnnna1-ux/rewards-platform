import { ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { createHash, randomBytes } from 'crypto';
import * as admin from 'firebase-admin';
import { DbService } from './db.service';
import { PlayIntegrityService } from './play-integrity.service';

const sha = (s: string) => createHash('sha256').update(s).digest('hex');

@Injectable()
export class AuthService {
  constructor(
    private db: DbService,
    private jwt: JwtService,
    private integrity: PlayIntegrityService,
  ) {
    if (!admin.apps.length) {
      admin.initializeApp({ credential: admin.credential.cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT!)) });
    }
  }

  async login(idToken: string, deviceId: string, integrityToken?: string) {
    let decoded: admin.auth.DecodedIdToken;
    try {
      decoded = await admin.auth().verifyIdToken(idToken);
    } catch {
      throw new UnauthorizedException('invalid token');
    }
    const phone = decoded.phone_number;
    const email = !phone && decoded.firebase?.sign_in_provider === 'google.com' && decoded.email_verified
      ? decoded.email?.toLowerCase()
      : undefined;
    if (!email && (!phone || !phone.startsWith('+964'))) throw new ForbiddenException('Iraqi numbers only');
    // اسم العمود ثابت من الكود وليس من المستخدم
    const column = email ? 'email' : 'phone';
    const identity = email ?? phone;

    await this.integrity.verifyForLogin(integrityToken, deviceId);

    const deviceHash = sha(deviceId + process.env.DEVICE_PEPPER);

    const existing = await this.db.query(`select id, device_hash, status from users where ${column}=$1`, [identity]);
    let userId: string;

    if (!existing.rowCount) {
      const taken = await this.db.query('select 1 from users where device_hash=$1', [deviceHash]);
      if (taken.rowCount) throw new ForbiddenException('device already registered');
      const r = await this.db.query(`insert into users(${column}, device_hash) values ($1,$2) returning id`, [identity, deviceHash]);
      userId = r.rows[0].id;
    } else {
      const u = existing.rows[0];
      if (u.status !== 'active') throw new ForbiddenException('account blocked');
      if (u.device_hash !== deviceHash) {
        const taken = await this.db.query('select 1 from users where device_hash=$1', [deviceHash]);
        if (taken.rowCount) throw new ForbiddenException('device already registered');
        await this.db.query('update users set device_hash=$1 where id=$2', [deviceHash, u.id]);
      }
      userId = u.id;
    }
    return this.issue(userId);
  }

  private async issue(userId: string) {
    const accessToken = await this.jwt.signAsync({ sub: userId });
    const refreshToken = randomBytes(48).toString('base64url');
    await this.db.query(
      "insert into refresh_tokens(user_id, token_hash, expires_at) values ($1,$2, now() + interval '30 days')",
      [userId, sha(refreshToken)],
    );
    return { accessToken, refreshToken };
  }

  async refresh(token: string) {
    const r = await this.db.query(
      'update refresh_tokens set revoked=true where token_hash=$1 and revoked=false and expires_at>now() returning user_id',
      [sha(token)],
    );
    if (!r.rowCount) throw new UnauthorizedException();
    const u = await this.db.query('select status from users where id=$1', [r.rows[0].user_id]);
    if (u.rows[0]?.status !== 'active') throw new ForbiddenException();
    return this.issue(r.rows[0].user_id);
  }
}
