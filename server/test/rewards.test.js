const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');

const {
  DEFAULT_USER_SHARE_PERCENT,
  WalletService,
  computeMinWithdrawMicro,
  getEnabledWithdrawMethods,
  getUserSharePercent,
  isValidDestination,
} = require('../dist/wallet.service');
const { PostbackService } = require('../dist/postback.service');

test('user share defaults to 25% and ignores invalid values', () => {
  assert.equal(DEFAULT_USER_SHARE_PERCENT, 25);
  assert.equal(getUserSharePercent({}), 25);
  assert.equal(getUserSharePercent({ USER_SHARE_PERCENT: '' }), 25);
  assert.equal(getUserSharePercent({ USER_SHARE_PERCENT: '-5' }), 25);
  assert.equal(getUserSharePercent({ USER_SHARE_PERCENT: '150' }), 25);
  assert.equal(getUserSharePercent({ USER_SHARE_PERCENT: 'abc' }), 25);
  assert.equal(getUserSharePercent({ USER_SHARE_PERCENT: '20' }), 20);
});

test('minimum withdrawal micro-USD is computed as ceiling of 10,000 IQD equivalent', () => {
  assert.equal(computeMinWithdrawMicro(10000, 1300), 7692308);
  assert.equal(computeMinWithdrawMicro(10000, 1310), 7633588);
  assert.equal(computeMinWithdrawMicro(10000, 1500), 6666667);
});

test('enabled withdraw methods default to empty and filter invalid entries', () => {
  assert.deepEqual(getEnabledWithdrawMethods({}), []);
  assert.deepEqual(
    getEnabledWithdrawMethods({ ENABLED_WITHDRAW_METHODS: 'asiacell, invalid, ZAINCASH, asiacell' }),
    ['asiacell', 'zaincash'],
  );
});

test('destination validation enforces Iraqi phones and email for googleplay', () => {
  assert.equal(isValidDestination('asiacell', '07701234567'), true);
  assert.equal(isValidDestination('zain', '+9647801234567'), true);
  assert.equal(isValidDestination('zaincash', '7501234567'), true);
  assert.equal(isValidDestination('zaincash', '06601234567'), false);
  assert.equal(isValidDestination('asiacell', 'name@gmail.com'), false);
  assert.equal(isValidDestination('googleplay', 'name@gmail.com'), true);
  assert.equal(isValidDestination('googleplay', '07701234567'), false);
});

test('WalletService reads and updates app_settings and computes minWithdrawMicro', async () => {
  const rows = new Map();
  rows.set(1, { usd_to_iqd: 1300, min_withdraw_iqd: 10000, updated_at: new Date('2026-12-21T10:00:00.000Z') });
  const fakeDb = {
    async query(sql, params) {
      if (sql.includes('select usd_to_iqd')) {
        return { rowCount: 1, rows: [rows.get(1)] };
      }
      if (sql.includes('insert into app_settings')) {
        const updated = { usd_to_iqd: params[0], min_withdraw_iqd: params[1], updated_at: new Date('2026-12-21T12:00:00.000Z') };
        rows.set(1, updated);
        return { rowCount: 1, rows: [updated] };
      }
      throw new Error(`Unexpected SQL: ${sql}`);
    },
  };
  const prev = process.env.ENABLED_WITHDRAW_METHODS;
  delete process.env.ENABLED_WITHDRAW_METHODS;
  try {
    const svc = new WalletService(fakeDb);
    const initial = await svc.getSettings();
    assert.equal(initial.usdToIqd, 1300);
    assert.equal(initial.minWithdrawMicro, 7692308);
    assert.equal(initial.userSharePercent, 25);
    assert.equal(initial.rateDate, '2026-12-21');
    assert.deepEqual(initial.enabledWithdrawMethods, []);

    const updated = await svc.updateExchangeRate(1500);
    assert.equal(updated.usdToIqd, 1500);
    assert.equal(updated.minWithdrawMicro, 6666667);

    await assert.rejects(() => svc.updateExchangeRate(100), /between 500 and 10000/);
    await assert.rejects(() => svc.updateExchangeRate(1300.5), /integer/);
  } finally {
    if (prev !== undefined) process.env.ENABLED_WITHDRAW_METHODS = prev;
  }
});

test('WalletService blocks withdrawals for disabled methods and blocked users', async () => {
  const fakeDb = {
    async query(sql) {
      if (sql.includes('select usd_to_iqd')) {
        return { rowCount: 1, rows: [{ usd_to_iqd: 1300, min_withdraw_iqd: 10000, updated_at: new Date() }] };
      }
      throw new Error(`Unexpected SQL: ${sql}`);
    },
    async tx(fn) {
      const client = {
        async query(sql) {
          if (sql.includes('select created_at, status')) {
            return { rowCount: 1, rows: [{ created_at: new Date('2025-01-01'), status: 'blocked' }] };
          }
          throw new Error(`Unexpected TX SQL: ${sql}`);
        },
      };
      return fn(client);
    },
  };
  const svc = new WalletService(fakeDb);
  delete process.env.ENABLED_WITHDRAW_METHODS;
  await assert.rejects(
    () => svc.requestWithdrawal('11111111-1111-4111-8111-111111111111', 8000000, 'asiacell', '07701234567'),
    /withdrawal method unavailable/,
  );

  process.env.ENABLED_WITHDRAW_METHODS = 'asiacell';
  try {
    await assert.rejects(
      () => svc.requestWithdrawal('11111111-1111-4111-8111-111111111111', 8000000, 'asiacell', '07701234567'),
      /account blocked/,
    );
    assert.throws(() => svc.listByStatus('bogus'), /invalid status/);
  } finally {
    delete process.env.ENABLED_WITHDRAW_METHODS;
  }
});

test('PostbackService applies 25% default share and rejects malformed revenue strings', async () => {
  const userId = '11111111-1111-4111-8111-111111111111';
  const secret = 'test-secret-value';
  const credits = [];
  const pb = new PostbackService({
    async credit(...args) {
      credits.push(args);
      return { applied: true };
    },
    async blockUser() {},
  });

  process.env.OFFERWALL_ACME_ENABLED = 'true';
  process.env.OFFERWALL_ACME_SECRET = secret;
  delete process.env.USER_SHARE_PERCENT;

  try {
    const txId = 'tx-1';
    const revenue = '2.00';
    const sig = crypto.createHmac('sha256', secret).update(`${userId}|${txId}|${revenue}`).digest('hex');
    await pb.offerwall('acme', { user_id: userId, tx_id: txId, revenue_usd: revenue, sig }, '');
    assert.equal(credits.length, 1);
    assert.equal(credits[0][1], 500000); // 25% of $2.00

    const badRev = '2.00abc';
    const badSig = crypto.createHmac('sha256', secret).update(`${userId}|tx-2|${badRev}`).digest('hex');
    await assert.rejects(
      () => pb.offerwall('acme', { user_id: userId, tx_id: 'tx-2', revenue_usd: badRev, sig: badSig }, ''),
    );
  } finally {
    delete process.env.OFFERWALL_ACME_ENABLED;
    delete process.env.OFFERWALL_ACME_SECRET;
  }
});

const {
  PlayIntegrityService,
  validateIntegrityPayload,
} = require('../dist/play-integrity.service');

test('Play Integrity payload validation checks package, nonce, timestamp, app, and device verdicts', () => {
  const pkg = 'iq.maksaab.rewards_app';
  const deviceId = 'android-device-12345';
  const nonce = 'server-issued-test-nonce';
  const now = 1_766_000_000_000;

  const valid = {
    requestDetails: { requestPackageName: pkg, nonce, timestampMillis: String(now - 30_000) },
    appIntegrity: { appRecognitionVerdict: 'PLAY_RECOGNIZED' },
    deviceIntegrity: { deviceRecognitionVerdict: ['MEETS_DEVICE_INTEGRITY'] },
  };
  assert.deepEqual(validateIntegrityPayload(valid, { packageName: pkg, expectedNonce: nonce, nowMs: now }), { ok: true });

  assert.equal(
    validateIntegrityPayload(
      { ...valid, requestDetails: { ...valid.requestDetails, requestPackageName: 'com.evil.clone' } },
      { packageName: pkg, expectedNonce: nonce, nowMs: now },
    ).ok,
    false,
  );
  assert.equal(
    validateIntegrityPayload(
      { ...valid, requestDetails: { ...valid.requestDetails, nonce: 'wrong-nonce' } },
      { packageName: pkg, expectedNonce: nonce, nowMs: now },
    ).ok,
    false,
  );
  assert.equal(
    validateIntegrityPayload(
      { ...valid, requestDetails: { ...valid.requestDetails, timestampMillis: String(now - 10 * 60_000) } },
      { packageName: pkg, expectedNonce: nonce, nowMs: now },
    ).ok,
    false,
  );
  assert.equal(
    validateIntegrityPayload(
      { ...valid, appIntegrity: { appRecognitionVerdict: 'UNRECOGNIZED_VERSION' } },
      { packageName: pkg, expectedNonce: nonce, nowMs: now },
    ).ok,
    false,
  );
  assert.equal(
    validateIntegrityPayload(
      { ...valid, deviceIntegrity: { deviceRecognitionVerdict: ['MEETS_BASIC_INTEGRITY'] } },
      { packageName: pkg, expectedNonce: nonce, nowMs: now },
    ).ok,
    false,
  );
  assert.deepEqual(
    validateIntegrityPayload(
      { ...valid, deviceIntegrity: { deviceRecognitionVerdict: ['MEETS_BASIC_INTEGRITY'] } },
      { packageName: pkg, expectedNonce: nonce, nowMs: now, allowBasicIntegrity: true },
    ),
    { ok: true },
  );
});

test('PlayIntegrityService skips when disabled and requires valid token when enabled', async () => {
  const svc = new PlayIntegrityService();
  delete process.env.PLAY_INTEGRITY_ENABLED;
  await svc.verifyForLogin(undefined, 'android-device-12345');

  process.env.PLAY_INTEGRITY_ENABLED = 'true';
  try {
    await assert.rejects(() => svc.verifyForLogin(undefined, 'android-device-12345'), /integrity token required/);
  } finally {
    delete process.env.PLAY_INTEGRITY_ENABLED;
  }
});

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
