#!/usr/bin/env python3
"""Run from the repo root: python3 apply_integrity_nonce.py
Replaces the deviceId-derived Play Integrity nonce with a server-issued, one-time nonce.
Writes nothing unless every expected snippet is found exactly once."""
from pathlib import Path

files = {}


def sub(path, old, new):
    text = files.get(path) or Path(path).read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise SystemExit(f"{path}: expected exactly one match for {old!r}; nothing was changed")
    files[path] = text.replace(old, new)


def append(path, extra):
    text = files.get(path) or Path(path).read_text(encoding="utf-8")
    files[path] = text.rstrip("\n") + "\n" + extra


S = "server/src/play-integrity.service.ts"
sub(S, "import { createHash, createSign } from 'crypto';",
    "import { createHash, createSign, randomBytes } from 'crypto';\nimport { DbService } from './db.service';")
sub(S, """export function expectedIntegrityNonce(deviceId: string): string {
  return createHash('sha256').update(deviceId).digest('base64url');
}
""", """const hashNonce = (s: string) => createHash('sha256').update(s).digest('hex');
const hashDevice = (deviceId: string) => hashNonce(deviceId + process.env.DEVICE_PEPPER);
""")
sub(S, """  private cachedAccessToken: { token: string; expiresAtMs: number } | null = null;
""", """  private cachedAccessToken: { token: string; expiresAtMs: number } | null = null;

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
""")
sub(S, """    const check = validateIntegrityPayload(payload, {
      packageName: pkg,
      expectedNonce: expectedIntegrityNonce(deviceId),
""", """    const nonce = payload.requestDetails?.nonce;
    if (!nonce || !(await this.consumeNonce(nonce, deviceId))) {
      this.log.warn('Play Integrity rejected login: unknown, expired or reused nonce');
      throw new ForbiddenException('integrity check failed');
    }
    const check = validateIntegrityPayload(payload, {
      packageName: pkg,
      expectedNonce: nonce,
""")

C = "server/src/controllers.ts"
sub(C, "import { AdminGuard, JwtGuard } from './guards';",
    "import { AdminGuard, JwtGuard } from './guards';\nimport { PlayIntegrityService } from './play-integrity.service';")
sub(C, "class RefreshDto {",
    "class NonceDto {\n  @IsString() @Length(8, 128) deviceId: string;\n}\nclass RefreshDto {")
sub(C, "  constructor(private auth: AuthService) {}\n", """  constructor(private auth: AuthService, private integrity: PlayIntegrityService) {}

  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @Post('integrity-nonce')
  nonce(@Body() d: NonceDto) { return this.integrity.issueNonce(d.deviceId); }
""")

append("server/schema.sql", """
-- Play Integrity: nonce يصدره الخادم ويُستخدم مرة واحدة.
create table if not exists integrity_nonces (
  nonce_hash text primary key,
  device_hash text not null,
  expires_at timestamptz not null
);
""")

T = "server/test/rewards.test.js"
sub(T, "  expectedIntegrityNonce,\n", "")
sub(T, "const nonce = expectedIntegrityNonce(deviceId);", "const nonce = 'server-issued-test-nonce';")
append(T, """
test('PlayIntegrityService nonce is random, bound to the device, and single use', async () => {
  const rows = new Map();
  const svc = new PlayIntegrityService({
    query: async (sql, p) => {
      if (sql.startsWith('insert')) rows.set(p[0], p[1]);
      if (!sql.includes('returning')) return { rowCount: 0 };
      const hit = rows.get(p[0]) === p[1];
      if (hit) rows.delete(p[0]);
      return { rowCount: hit ? 1 : 0 };
    },
  });
  const { nonce } = await svc.issueNonce('device-aaaa');
  assert.notEqual(nonce, (await svc.issueNonce('device-aaaa')).nonce);
  assert.equal(await svc.consumeNonce(nonce, 'device-bbbb'), false);
  assert.equal(await svc.consumeNonce(nonce, 'device-aaaa'), true);
  assert.equal(await svc.consumeNonce(nonce, 'device-aaaa'), false);
});
""")

sub("docs/PRIVACY_POLICY.md", "باستخدام `nonce = base64url(sha256(deviceId))`",
    "باستخدام `nonce` تطلبه من `POST /auth/integrity-nonce` بإرسال `deviceId`")

for path, text in files.items():
    Path(path).write_text(text, encoding="utf-8", newline="\n")
    print("updated", path)
