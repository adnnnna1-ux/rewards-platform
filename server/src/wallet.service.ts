import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PoolClient } from 'pg';
import { randomUUID } from 'crypto';
import { DbService } from './db.service';

export const WITHDRAW_METHODS = ['asiacell', 'zain', 'zaincash', 'asiahawala', 'googleplay'];

@Injectable()
export class WalletService {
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
    const h = await this.db.query(
      'select amount_micro, kind, created_at from ledger where user_id=$1 order by id desc limit 50',
      [userId],
    );
    return { user: u.rows[0], history: h.rows };
  }

  async config(userId: string) {
    const [usage, settings] = await Promise.all([
      this.db.query(
        "select count(*)::int as n from ledger where user_id=$1 and kind='ad_reward' and created_at >= date_trunc('day', now())",
        [userId],
      ),
      this.db.query('select usd_to_iqd, min_withdraw_iqd, updated_at from app_settings where id=1'),
    ]);
    if (!settings.rowCount) throw new Error('app_settings is not initialized; apply server/schema.sql');
    const rate = Number(settings.rows[0].usd_to_iqd);
    const minIqd = Number(settings.rows[0].min_withdraw_iqd);
    return {
      usdToIqd: rate,
      minWithdrawIqd: minIqd,
      minWithdrawMicro: Math.ceil((minIqd / rate) * 1_000_000),
      exchangeRateUpdatedAt: settings.rows[0].updated_at,
      userSharePercent: Number(process.env.USER_SHARE_PERCENT || 30),
      adRewardMicro: 0,
      maxAdsPerDay: 0,
      adsToday: usage.rows[0].n,
    };
  }

  async adminSettings() {
    const r = await this.db.query('select usd_to_iqd, min_withdraw_iqd, updated_at from app_settings where id=1');
    if (!r.rowCount) throw new Error('app_settings is not initialized; apply server/schema.sql');
    return r.rows[0];
  }

  async updateExchangeRate(rate: number) {
    const r = await this.db.query(
      'update app_settings set usd_to_iqd=$1, updated_at=now() where id=1 returning usd_to_iqd, min_withdraw_iqd, updated_at',
      [rate],
    );
    if (!r.rowCount) throw new Error('app_settings is not initialized; apply server/schema.sql');
    return r.rows[0];
  }

  private async minimumWithdrawalMicro() {
    const r = await this.db.query('select usd_to_iqd, min_withdraw_iqd from app_settings where id=1');
    if (!r.rowCount) throw new Error('app_settings is not initialized; apply server/schema.sql');
    return Math.ceil((Number(r.rows[0].min_withdraw_iqd) / Number(r.rows[0].usd_to_iqd)) * 1_000_000);
  }

  // ---------- السحب ----------
  async requestWithdrawal(userId: string, amount: number, method: string, destination: string) {
    const min = await this.minimumWithdrawalMicro();
    if (amount < min) throw new BadRequestException('below minimum');
    if (!WITHDRAW_METHODS.includes(method)) throw new BadRequestException('bad method');
    if (!/^\+?[0-9A-Za-z@._-]{5,40}$/.test(destination)) throw new BadRequestException('bad destination');

    return this.db.tx(async (c) => {
      const u = await c.query('select created_at from users where id=$1 for update', [userId]);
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
        [id, userId, amount, method, destination],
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
      return w;
    });
  }

  blockUser(id: string) {
    return this.db.query("update users set status='blocked' where id=$1", [id]);
  }
}
