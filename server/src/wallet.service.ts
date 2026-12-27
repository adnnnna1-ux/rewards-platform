import { BadRequestException, ForbiddenException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { PoolClient } from 'pg';
import { randomUUID } from 'crypto';
import { DbService } from './db.service';

export const WITHDRAW_METHODS = ['asiacell', 'zain', 'zaincash', 'asiahawala', 'googleplay'];
export const WITHDRAW_STATUSES = ['pending', 'approved', 'paid', 'rejected'];
export const DEFAULT_USER_SHARE_PERCENT = 25;
export const DEFAULT_MIN_WITHDRAW_IQD = 10_000;
export const MIN_USD_TO_IQD = 500;
export const MAX_USD_TO_IQD = 10_000;
export const FALLBACK_MIN_WITHDRAW_MICRO = 7_633_588;

export function getUserSharePercent(env: NodeJS.ProcessEnv = process.env): number {
  const raw = env.USER_SHARE_PERCENT;
  if (raw === undefined || raw.trim() === '') return DEFAULT_USER_SHARE_PERCENT;
  const parsed = Number(raw);
  if (!Number.isFinite(parsed) || parsed < 0 || parsed > 100) return DEFAULT_USER_SHARE_PERCENT;
  return parsed;
}

export function getEnabledWithdrawMethods(env: NodeJS.ProcessEnv = process.env): string[] {
  const raw = env.ENABLED_WITHDRAW_METHODS || '';
  return raw
    .split(',')
    .map((s) => s.trim().toLowerCase())
    .filter((s, i, arr) => WITHDRAW_METHODS.includes(s) && arr.indexOf(s) === i);
}

export function computeMinWithdrawMicro(minWithdrawIqd: number, usdToIqd: number): number {
  return Math.ceil((minWithdrawIqd / usdToIqd) * 1_000_000);
}

export function isValidDestination(method: string, destination: string): boolean {
  const trimmed = destination.trim();
  if (method === 'googleplay') {
    return trimmed.length <= 40 && /^[\w.+-]+@[\w-]+\.[\w.-]+$/.test(trimmed);
  }
  const compact = trimmed.replace(/[\s-]/g, '');
  return /^(\+?964|0)?7[0-9]{9}$/.test(compact);
}

export interface AppSettingsSnapshot {
  minWithdrawMicro: number;
  minWithdrawIqd: number;
  userSharePercent: number;
  usdToIqd: number | null;
  rateDate: string | null;
  updatedAt: string | null;
  enabledWithdrawMethods: string[];
}

@Injectable()
export class WalletService {
  private log = new Logger('Wallet');

  constructor(private db: DbService) {}

  /** الدالة الوحيدة اللي تغيّر الرصيد. لازم تنستدعى داخل transaction. */
  async post(c: PoolClient, userId: string, amount: number, kind: string, ref: string, meta: any = {}) {
    const u = await c.query('select balance_micro, status from users where id=$1 for update', [userId]);
    if (!u.rowCount) throw new NotFoundException('user');
    if (amount > 0 && u.rows[0].status !== 'active') return { applied: false, reason: 'blocked' };

    const dup = await c.query('select 1 from ledger where ref=$1', [ref]);
    if (dup.rowCount) return { applied: false, reason: 'duplicate' };

    const newBal = u.rows[0].balance_micro + amount;
    if (newBal < 0) throw new BadRequestException('insufficient balance');

    await c.query(
      'insert into ledger(user_id, amount_micro, kind, ref, balance_after, meta) values ($1,$2,$3,$4,$5,$6)',
      [userId, amount, kind, ref, newBal, JSON.stringify(meta)],
    );
    await c.query('update users set balance_micro=$1 where id=$2', [newBal, userId]);
    return { applied: true, balance: newBal };
  }

  async credit(userId: string, amount: number, kind: string, ref: string, meta: any = {}) {
    try {
      return await this.db.tx((c) => this.post(c, userId, amount, kind, ref, meta));
    } catch (e: any) {
      if (e.code === '23505') return { applied: false, reason: 'duplicate' };
      throw e;
    }
  }

  async me(userId: string) {
    const u = await this.db.query('select id, phone, balance_micro from users where id=$1', [userId]);
    if (!u.rowCount) throw new NotFoundException('user');
    const pending = await this.db.query(
      "select coalesce(sum(amount_micro), 0) as pending_micro from withdrawals where user_id=$1 and status in ('pending','approved')",
      [userId],
    );
    const earned = await this.db.query(
      "select coalesce(sum(amount_micro), 0) as lifetime_earned_micro from ledger where user_id=$1 and kind in ('offer','offer_reversal')",
      [userId],
    );
    const h = await this.db.query(
      'select amount_micro, kind, created_at from ledger where user_id=$1 order by id desc limit 50',
      [userId],
    );
    return {
      user: {
        ...u.rows[0],
        pending_micro: Number(pending.rows[0]?.pending_micro || 0),
        lifetime_earned_micro: Number(earned.rows[0]?.lifetime_earned_micro || 0),
      },
      history: h.rows,
    };
  }

  private formatSettingsRow(row: { usd_to_iqd: number; min_withdraw_iqd: number; updated_at: Date | string }): AppSettingsSnapshot {
    const usdToIqd = Number(row.usd_to_iqd);
    const minWithdrawIqd = Number(row.min_withdraw_iqd);
    const updatedAt = new Date(row.updated_at).toISOString();
    return {
      minWithdrawMicro: computeMinWithdrawMicro(minWithdrawIqd, usdToIqd),
      minWithdrawIqd,
      userSharePercent: getUserSharePercent(),
      usdToIqd,
      rateDate: updatedAt.slice(0, 10),
      updatedAt,
      enabledWithdrawMethods: getEnabledWithdrawMethods(),
    };
  }

  /**
   * قراءة إعدادات العملة والسحب من جدول app_settings (المصدر الأساسي)،
   * مع الرجوع لمتغيرات البيئة فقط إذا لم يوجد صف في الجدول.
   */
  async getSettings(): Promise<AppSettingsSnapshot> {
    const r = await this.db.query('select usd_to_iqd, min_withdraw_iqd, updated_at from app_settings where id=1');
    if (r.rowCount) {
      return this.formatSettingsRow(r.rows[0]);
    }
    const envRate = Number(process.env.USD_IQD_RATE);
    const validRate = Number.isFinite(envRate) && envRate >= MIN_USD_TO_IQD && envRate <= MAX_USD_TO_IQD ? envRate : null;
    const configuredMin = Number(process.env.MIN_WITHDRAW_MICRO);
    const minWithdrawMicro =
      Number.isFinite(configuredMin) && configuredMin > 0
        ? Math.ceil(configuredMin)
        : validRate
          ? computeMinWithdrawMicro(DEFAULT_MIN_WITHDRAW_IQD, validRate)
          : FALLBACK_MIN_WITHDRAW_MICRO;
    return {
      minWithdrawMicro,
      minWithdrawIqd: DEFAULT_MIN_WITHDRAW_IQD,
      userSharePercent: getUserSharePercent(),
      usdToIqd: validRate,
      rateDate: process.env.USD_IQD_RATE_DATE || null,
      updatedAt: null,
      enabledWithdrawMethods: getEnabledWithdrawMethods(),
    };
  }

  async config() {
    const s = await this.getSettings();
    return {
      minWithdrawMicro: s.minWithdrawMicro,
      minWithdrawIqd: s.minWithdrawIqd,
      userSharePercent: s.userSharePercent,
      usdToIqd: s.usdToIqd,
      rateDate: s.rateDate,
      enabledWithdrawMethods: s.enabledWithdrawMethods,
    };
  }

  async updateExchangeRate(usdToIqd: number): Promise<AppSettingsSnapshot> {
    if (!Number.isInteger(usdToIqd) || usdToIqd < MIN_USD_TO_IQD || usdToIqd > MAX_USD_TO_IQD) {
      throw new BadRequestException(`usdToIqd must be an integer between ${MIN_USD_TO_IQD} and ${MAX_USD_TO_IQD}`);
    }
    const r = await this.db.query(
      `insert into app_settings(id, usd_to_iqd, min_withdraw_iqd, updated_at)
       values (1, $1, $2, now())
       on conflict (id) do update set usd_to_iqd = excluded.usd_to_iqd, updated_at = now()
       returning usd_to_iqd, min_withdraw_iqd, updated_at`,
      [usdToIqd, DEFAULT_MIN_WITHDRAW_IQD],
    );
    const snapshot = this.formatSettingsRow(r.rows[0]);
    this.log.log(`AUDIT exchange_rate updated usdToIqd=${usdToIqd} minWithdrawMicro=${snapshot.minWithdrawMicro}`);
    return snapshot;
  }

  // ---------- السحب ----------
  async requestWithdrawal(userId: string, amount: number, method: string, destination: string) {
    if (!WITHDRAW_METHODS.includes(method)) throw new BadRequestException('bad method');
    if (!getEnabledWithdrawMethods().includes(method)) {
      throw new ForbiddenException('withdrawal method unavailable');
    }
    const settings = await this.getSettings();
    if (amount < settings.minWithdrawMicro) throw new BadRequestException('below minimum');
    if (!isValidDestination(method, destination)) throw new BadRequestException('bad destination');

    const normalizedDest = destination.trim();

    return this.db.tx(async (c) => {
      const u = await c.query('select created_at, status from users where id=$1 for update', [userId]);
      if (!u.rowCount) throw new NotFoundException('user');
      if (u.rows[0].status !== 'active') throw new ForbiddenException('account blocked');
      const ageH = (Date.now() - new Date(u.rows[0].created_at).getTime()) / 3600000;
      if (ageH < Number(process.env.WITHDRAW_MIN_ACCOUNT_AGE_HOURS || 24)) {
        throw new ForbiddenException('account too new');
      }
      const pending = await c.query(
        "select 1 from withdrawals where user_id=$1 and status in ('pending','approved')",
        [userId],
      );
      if (pending.rowCount) throw new BadRequestException('you already have an open request');

      const id = randomUUID();
      await c.query(
        'insert into withdrawals(id, user_id, amount_micro, method, destination) values ($1,$2,$3,$4,$5)',
        [id, userId, amount, method, normalizedDest],
      );
      await this.post(c, userId, -amount, 'withdraw', `wd:${id}`, { id });
      return { id, status: 'pending' };
    });
  }

  listMine(userId: string) {
    return this.db
      .query('select id, amount_micro, method, status, created_at from withdrawals where user_id=$1 order by created_at desc limit 50', [userId])
      .then((r) => r.rows);
  }

  listByStatus(status: string) {
    if (!WITHDRAW_STATUSES.includes(status)) throw new BadRequestException('invalid status');
    return this.db
      .query('select * from withdrawals where status=$1 order by created_at limit 200', [status])
      .then((r) => r.rows);
  }

  private async move(id: string, from: string[], to: string, note?: string) {
    const r = await this.db.query(
      'update withdrawals set status=$1, note=coalesce($2,note), updated_at=now() where id=$3 and status = any($4) returning *',
      [to, note ?? null, id, from],
    );
    if (!r.rowCount) throw new BadRequestException('invalid state');
    this.log.log(`AUDIT withdrawal id=${id} status=${to}`);
    return r.rows[0];
  }

  approve(id: string) { return this.move(id, ['pending'], 'approved'); }
  markPaid(id: string) { return this.move(id, ['approved'], 'paid'); }

  async reject(id: string, note?: string) {
    return this.db.tx(async (c) => {
      const r = await c.query(
        "update withdrawals set status='rejected', note=$2, updated_at=now() where id=$1 and status in ('pending','approved') returning *",
        [id, note ?? null],
      );
      if (!r.rowCount) throw new BadRequestException('invalid state');
      const w = r.rows[0];
      await this.post(c, w.user_id, w.amount_micro, 'withdraw_refund', `wd_refund:${id}`, { id });
      this.log.log(`AUDIT withdrawal id=${id} status=rejected refundMicro=${w.amount_micro}`);
      return w;
    });
  }

  async blockUser(id: string) {
    const r = await this.db.query("update users set status='blocked' where id=$1 returning id, status", [id]);
    if (!r.rowCount) throw new NotFoundException('user');
    this.log.log(`AUDIT user id=${id} status=blocked`);
    return r.rows[0];
  }

  async unblockUser(id: string) {
    const r = await this.db.query("update users set status='active' where id=$1 returning id, status", [id]);
    if (!r.rowCount) throw new NotFoundException('user');
    this.log.log(`AUDIT user id=${id} status=active`);
    return r.rows[0];
  }

  async ping() {
    await this.db.query('select 1');
    return { status: 'ok', timestamp: new Date().toISOString() };
  }

  async getStats() {
    const users = await this.db.query(
      `select
         count(*)::int as total_users,
         count(*) filter (where status = 'active')::int as active_users,
         count(*) filter (where status = 'blocked')::int as blocked_users,
         coalesce(sum(balance_micro), 0)::bigint as total_liability_micro
       from users`,
    );
    const withdrawals = await this.db.query(
      `select
         count(*) filter (where status = 'pending')::int as pending_count,
         coalesce(sum(amount_micro) filter (where status = 'pending'), 0)::bigint as pending_micro,
         count(*) filter (where status = 'approved')::int as approved_count,
         coalesce(sum(amount_micro) filter (where status = 'approved'), 0)::bigint as approved_micro,
         count(*) filter (where status = 'paid')::int as paid_count,
         coalesce(sum(amount_micro) filter (where status = 'paid'), 0)::bigint as paid_micro,
         count(*) filter (where status = 'rejected')::int as rejected_count
       from withdrawals`,
    );
    const ledger = await this.db.query(
      `select
         coalesce(sum(case when kind = 'offer' then amount_micro when kind = 'offer_reversal' then amount_micro else 0 end), 0)::bigint as net_user_rewards_micro,
         coalesce(sum(case when kind = 'offer' then coalesce((meta->>'revenue')::bigint, 0) else 0 end), 0)::bigint as gross_offer_revenue_micro
       from ledger`,
    );
    const grossRevenue = Number(ledger.rows[0]?.gross_offer_revenue_micro || 0);
    const netUserRewards = Number(ledger.rows[0]?.net_user_rewards_micro || 0);
    return {
      users: {
        total: Number(users.rows[0]?.total_users || 0),
        active: Number(users.rows[0]?.active_users || 0),
        blocked: Number(users.rows[0]?.blocked_users || 0),
        totalLiabilityMicro: Number(users.rows[0]?.total_liability_micro || 0),
      },
      withdrawals: {
        pendingCount: Number(withdrawals.rows[0]?.pending_count || 0),
        pendingMicro: Number(withdrawals.rows[0]?.pending_micro || 0),
        approvedCount: Number(withdrawals.rows[0]?.approved_count || 0),
        approvedMicro: Number(withdrawals.rows[0]?.approved_micro || 0),
        paidCount: Number(withdrawals.rows[0]?.paid_count || 0),
        paidMicro: Number(withdrawals.rows[0]?.paid_micro || 0),
        rejectedCount: Number(withdrawals.rows[0]?.rejected_count || 0),
      },
      revenue: {
        grossOfferRevenueMicro: grossRevenue,
        netUserRewardsMicro: netUserRewards,
        estimatedPlatformShareMicro: Math.max(0, grossRevenue - netUserRewards),
      },
      settings: await this.getSettings(),
    };
  }

  async getUserDetail(id: string) {
    const u = await this.db.query('select id, phone, balance_micro, status, created_at from users where id=$1', [id]);
    if (!u.rowCount) throw new NotFoundException('user');
    const pending = await this.db.query(
      "select coalesce(sum(amount_micro), 0)::bigint as pending_micro from withdrawals where user_id=$1 and status in ('pending','approved')",
      [id],
    );
    const earned = await this.db.query(
      "select coalesce(sum(amount_micro), 0)::bigint as lifetime_earned_micro from ledger where user_id=$1 and kind in ('offer','offer_reversal')",
      [id],
    );
    const wds = await this.db.query(
      'select id, amount_micro, method, destination, status, note, created_at, updated_at from withdrawals where user_id=$1 order by created_at desc limit 50',
      [id],
    );
    const ledger = await this.db.query(
      'select id, amount_micro, kind, ref, balance_after, meta, created_at from ledger where user_id=$1 order by id desc limit 50',
      [id],
    );
    return {
      user: {
        ...u.rows[0],
        pending_micro: Number(pending.rows[0]?.pending_micro || 0),
        lifetime_earned_micro: Number(earned.rows[0]?.lifetime_earned_micro || 0),
      },
      withdrawals: wds.rows,
      ledger: ledger.rows,
    };
  }

  async listLedger(userId?: string, limit = 100) {
    const safeLimit = Math.min(Math.max(Math.trunc(Number(limit) || 100), 1), 200);
    if (userId) {
      return this.db
        .query(
          'select id, user_id, amount_micro, kind, ref, balance_after, meta, created_at from ledger where user_id=$1 order by id desc limit $2',
          [userId, safeLimit],
        )
        .then((r) => r.rows);
    }
    return this.db
      .query(
        'select id, user_id, amount_micro, kind, ref, balance_after, meta, created_at from ledger order by id desc limit $1',
        [safeLimit],
      )
      .then((r) => r.rows);
  }
}
