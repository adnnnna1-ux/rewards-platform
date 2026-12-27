import { ForbiddenException, Injectable, Logger, UnauthorizedException } from '@nestjs/common';
import { createHash, createSign, randomBytes } from 'crypto';
import { DbService } from './db.service';

const DEFAULT_PACKAGE_NAME = 'iq.maksaab.rewards_app';
const DEFAULT_MAX_AGE_MS = 5 * 60 * 1000;
const INTEGRITY_SCOPE = 'https://www.googleapis.com/auth/playintegrity';
const GOOGLE_TOKEN_URL = 'https://oauth2.googleapis.com/token';

interface ServiceAccount {
  client_email: string;
  private_key: string;
}

interface PlayIntegrityPayload {
  requestDetails?: {
    requestPackageName?: string;
    timestampMillis?: string | number;
    nonce?: string;
  };
  appIntegrity?: {
    appRecognitionVerdict?: string;
  };
  deviceIntegrity?: {
    deviceRecognitionVerdict?: string[];
  };
}

const hashNonce = (s: string) => createHash('sha256').update(s).digest('hex');
const hashDevice = (deviceId: string) => hashNonce(deviceId + process.env.DEVICE_PEPPER);

export function validateIntegrityPayload(
  payload: PlayIntegrityPayload | undefined,
  opts: {
    packageName: string;
    expectedNonce: string;
    nowMs?: number;
    maxAgeMs?: number;
    allowBasicIntegrity?: boolean;
  },
): { ok: boolean; reason?: string } {
  if (!payload || typeof payload !== 'object') {
    return { ok: false, reason: 'empty payload' };
  }
  const req = payload.requestDetails;
  if (!req || req.requestPackageName !== opts.packageName) {
    return { ok: false, reason: 'package mismatch' };
  }
  if (!req.nonce || req.nonce !== opts.expectedNonce) {
    return { ok: false, reason: 'nonce mismatch' };
  }
  const ts = Number(req.timestampMillis);
  const now = opts.nowMs ?? Date.now();
  const maxAge = opts.maxAgeMs ?? DEFAULT_MAX_AGE_MS;
  if (!Number.isFinite(ts) || ts <= 0 || Math.abs(now - ts) > maxAge) {
    return { ok: false, reason: 'stale token' };
  }
  if (payload.appIntegrity?.appRecognitionVerdict !== 'PLAY_RECOGNIZED') {
    return { ok: false, reason: 'app not recognized' };
  }
  const verdicts = Array.isArray(payload.deviceIntegrity?.deviceRecognitionVerdict)
    ? payload.deviceIntegrity!.deviceRecognitionVerdict!
    : [];
  const accepted = opts.allowBasicIntegrity
    ? ['MEETS_DEVICE_INTEGRITY', 'MEETS_STRONG_INTEGRITY', 'MEETS_BASIC_INTEGRITY']
    : ['MEETS_DEVICE_INTEGRITY', 'MEETS_STRONG_INTEGRITY'];
  if (!verdicts.some((v) => accepted.includes(v))) {
    return { ok: false, reason: 'device integrity failed' };
  }
  return { ok: true };
}

@Injectable()
export class PlayIntegrityService {
  private log = new Logger('PlayIntegrity');
  private cachedAccessToken: { token: string; expiresAtMs: number } | null = null;

  constructor(private db: DbService) {}

  async issueNonce(deviceId: string): Promise<{ nonce: string }> {
    const nonce = randomBytes(32).toString('base64url');
    await this.db.query('delete from integrity_nonces where expires_at <= now()', []);
    await this.db.query(
      "insert into integrity_nonces(nonce_hash, device_hash, expires_at) values ($1,$2, now() + interval '5 minutes')",
      [hashNonce(nonce), hashDevice(deviceId)],
    );
    return { nonce };
  }

  /** Atomic delete: a nonce works once, only for the device that requested it. */
  async consumeNonce(nonce: string, deviceId: string): Promise<boolean> {
    const r = await this.db.query(
      'delete from integrity_nonces where nonce_hash=$1 and device_hash=$2 and expires_at > now() returning 1',
      [hashNonce(nonce), hashDevice(deviceId)],
    );
    return r.rowCount === 1;
  }

  isEnabled(): boolean {
    return process.env.PLAY_INTEGRITY_ENABLED === 'true';
  }

  private packageName(): string {
    return (process.env.PLAY_INTEGRITY_PACKAGE_NAME || DEFAULT_PACKAGE_NAME).trim();
  }

  private parseServiceAccount(): ServiceAccount {
    const raw = process.env.PLAY_INTEGRITY_SERVICE_ACCOUNT || process.env.FIREBASE_SERVICE_ACCOUNT;
    if (!raw) throw new Error('Missing PLAY_INTEGRITY_SERVICE_ACCOUNT or FIREBASE_SERVICE_ACCOUNT');
    const parsed = JSON.parse(raw) as Partial<ServiceAccount>;
    if (!parsed.client_email || !parsed.private_key) {
      throw new Error('Invalid service account JSON for Play Integrity');
    }
    return { client_email: parsed.client_email, private_key: parsed.private_key };
  }

  private async getAccessToken(): Promise<string> {
    const now = Date.now();
    if (this.cachedAccessToken && this.cachedAccessToken.expiresAtMs - 60_000 > now) {
      return this.cachedAccessToken.token;
    }
    const sa = this.parseServiceAccount();
    const iat = Math.floor(now / 1000);
    const header = Buffer.from(JSON.stringify({ alg: 'RS256', typ: 'JWT' })).toString('base64url');
    const claim = Buffer.from(
      JSON.stringify({
        iss: sa.client_email,
        scope: INTEGRITY_SCOPE,
        aud: GOOGLE_TOKEN_URL,
        iat,
        exp: iat + 3600,
      }),
    ).toString('base64url');
    const unsigned = `${header}.${claim}`;
    const signer = createSign('RSA-SHA256');
    signer.update(unsigned);
    signer.end();
    const signature = signer.sign(sa.private_key, 'base64url');

    const res = await fetch(GOOGLE_TOKEN_URL, {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: `${unsigned}.${signature}`,
      }),
    });
    if (!res.ok) {
      throw new Error(`OAuth token exchange failed: ${res.status}`);
    }
    const data = (await res.json()) as { access_token?: string; expires_in?: number };
    if (!data.access_token) {
      throw new Error('OAuth token response missing access_token');
    }
    this.cachedAccessToken = {
      token: data.access_token,
      expiresAtMs: now + (Number(data.expires_in) || 3600) * 1000,
    };
    return data.access_token;
  }

  async decodeToken(integrityToken: string, pkg: string): Promise<PlayIntegrityPayload> {
    const accessToken = await this.getAccessToken();
    const url = `https://playintegrity.googleapis.com/v1/${encodeURIComponent(pkg)}:decodeIntegrityToken`;
    const res = await fetch(url, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${accessToken}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({ integrity_token: integrityToken }),
    });
    if (!res.ok) {
      throw new UnauthorizedException('integrity check failed');
    }
    const data = (await res.json()) as { tokenPayloadExternal?: PlayIntegrityPayload };
    return data.tokenPayloadExternal || {};
  }

  async verifyForLogin(integrityToken: string | undefined, deviceId: string): Promise<void> {
    if (!this.isEnabled()) return;
    if (!integrityToken || integrityToken.trim().length < 20) {
      throw new ForbiddenException('integrity token required');
    }
    const pkg = this.packageName();
    let payload: PlayIntegrityPayload;
    try {
      payload = await this.decodeToken(integrityToken.trim(), pkg);
    } catch (e) {
      this.log.warn(`Play Integrity decode failed: ${(e as Error).message}`);
      throw new ForbiddenException('integrity check failed');
    }
    const nonce = payload.requestDetails?.nonce;
    if (!nonce || !(await this.consumeNonce(nonce, deviceId))) {
      this.log.warn('Play Integrity rejected login: unknown, expired or reused nonce');
      throw new ForbiddenException('integrity check failed');
    }
    const check = validateIntegrityPayload(payload, {
      packageName: pkg,
      expectedNonce: nonce,
      allowBasicIntegrity: process.env.PLAY_INTEGRITY_ALLOW_BASIC === 'true',
    });
    if (!check.ok) {
      this.log.warn(`Play Integrity rejected login: ${check.reason}`);
      throw new ForbiddenException('integrity check failed');
    }
  }
}
