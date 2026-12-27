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
  expectedIntegrityNonce,
  validateIntegrityPayload,
} = require('../dist/play-integrity.service');

test('Play Integrity payload validation checks package, nonce, timestamp, app, and device verdicts', () => {
  const pkg = 'iq.maksaab.rewards_app';
  const deviceId = 'android-device-12345';
  const nonce = expectedIntegrityNonce(deviceId);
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

test('WalletService ping, getStats, getUserDetail, and listLedger work as expected', async () => {
  const userId = '11111111-1111-4111-8111-111111111111';
  const fakeDb = {
    async query(sql) {
      if (sql === 'select 1') return { rowCount: 1, rows: [{ '?column?': 1 }] };
      if (sql.includes('total_liability_micro')) {
        return { rowCount: 1, rows: [{ total_users: 10, active_users: 9, blocked_users: 1, total_liability_micro: 5000000 }] };
      }
      if (sql.includes('pending_count')) {
        return {
          rowCount: 1,
          rows: [{ pending_count: 1, pending_micro: 2000000, approved_count: 0, approved_micro: 0, paid_count: 2, paid_micro: 15000000, rejected_count: 1 }],
        };
      }
      if (sql.includes('gross_offer_revenue_micro')) {
        return { rowCount: 1, rows: [{ gross_offer_revenue_micro: 80000000, net_user_rewards_micro: 20000000 }] };
      }
      if (sql.includes('select usd_to_iqd')) {
        return { rowCount: 1, rows: [{ usd_to_iqd: 1300, min_withdraw_iqd: 10000, updated_at: new Date('2026-12-26T00:00:00.000Z') }] };
      }
      if (sql.includes('select id, phone, balance_micro, status')) {
        return { rowCount: 1, rows: [{ id: userId, phone: '+9647701234567', balance_micro: 1000000, status: 'active', created_at: new Date() }] };
      }
      if (sql.includes('pending_micro from withdrawals')) {
        return { rowCount: 1, rows: [{ pending_micro: 2000000 }] };
      }
      if (sql.includes('lifetime_earned_micro from ledger')) {
        return { rowCount: 1, rows: [{ lifetime_earned_micro: 3000000 }] };
      }
      if (sql.includes('from withdrawals where user_id')) return { rowCount: 0, rows: [] };
      if (sql.includes('from ledger')) return { rowCount: 1, rows: [{ id: 1, user_id: userId, amount_micro: 500000, kind: 'offer' }] };
      throw new Error(`Unexpected SQL: ${sql}`);
    },
  };
  const svc = new WalletService(fakeDb);
  const ping = await svc.ping();
  assert.equal(ping.status, 'ok');

  const stats = await svc.getStats();
  assert.equal(stats.users.total, 10);
  assert.equal(stats.revenue.grossOfferRevenueMicro, 80000000);
  assert.equal(stats.revenue.netUserRewardsMicro, 20000000);
  assert.equal(stats.revenue.estimatedPlatformShareMicro, 60000000);
  assert.equal(stats.withdrawals.paidCount, 2);

  const detail = await svc.getUserDetail(userId);
  assert.equal(detail.user.pending_micro, 2000000);
  assert.equal(detail.user.lifetime_earned_micro, 3000000);

  const ledgerAll = await svc.listLedger(undefined, 50);
  assert.equal(ledgerAll.length, 1);
  const ledgerUser = await svc.listLedger(userId, 50);
  assert.equal(ledgerUser.length, 1);
});
