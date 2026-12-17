import { ForbiddenException, BadRequestException, Injectable, Logger } from '@nestjs/common';
import { createHmac, timingSafeEqual, verify } from 'crypto';
import { DbService } from './db.service';
import { WalletService } from './wallet.service';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

@Injectable()
export class PostbackService {
  private log = new Logger('Postback');
  private keys = new Map<string, string>();
  private fetchedAt = 0;

  constructor(private db: DbService, private wallet: WalletService) {}

  private async adMobKey(id: string) {
    if (!this.keys.has(id) || Date.now() - this.fetchedAt > 24 * 3600 * 1000) {
      const res = await fetch('https://www.gstatic.com/admob/reward/verifier-keys.json');
      const json: any = await res.json();
      this.keys = new Map(json.keys.map((k: any) => [String(k.keyId), k.pem]));
      this.fetchedAt = Date.now();
    }
    return this.keys.get(id);
  }

  /** إعلان مكافأة من AdMob (Server-Side Verification) */
  async admob(rawQuery: string) {
    const i = rawQuery.indexOf('&signature=');
    if (i < 0) throw new ForbiddenException();
    const message = rawQuery.substring(0, i);
    const p = new URLSearchParams(rawQuery);
    const sig = p.get('signature');
    const keyId = p.get('key_id');
    const pem = keyId && (await this.adMobKey(keyId));
    if (!sig || !pem) throw new ForbiddenException();

    const ok = verify('sha256', Buffer.from(message), { key: pem, dsaEncoding: 'der' }, Buffer.from(sig, 'base64url'));
    if (!ok) throw new ForbiddenException('bad signature');

    const userId = p.get('user_id') || '';
    const txId = p.get('transaction_id') || '';
    const adUnit = p.get('ad_unit') || '';
    if (!UUID.test(userId) || !txId) throw new BadRequestException();

    const allowed = (process.env.ADMOB_AD_UNITS || '').split(',').map((s) => s.trim()).filter(Boolean);
    if (allowed.length && !allowed.includes(adUnit)) throw new ForbiddenException('unknown ad unit');

    const cap = await this.db.query(
      "select count(*)::int as n from ledger where user_id=$1 and kind='ad_reward' and created_at >= date_trunc('day', now())",
      [userId],
    );
    if (cap.rows[0].n >= Number(process.env.MAX_ADS_PER_DAY || 30)) return { ignored: 'daily cap' };

    // AdMob ما يرسل قيمة الأرباح الحقيقية، فنستخدم مبلغ ثابت تحسبه من eCPM الفعلي
    const amount = Number(process.env.AD_REWARD_MICRO || 2000);
    return this.wallet.credit(userId, amount, 'ad_reward', `admob:${txId}`, { adUnit });
  }

  /** Offerwall عام. وقيمة الربح الحقيقية تجي من المزود، والمستخدم ياخذ نسبته منها. */
  async offerwall(provider: string, q: Record<string, string>) {
    if (!/^[a-z0-9_]+$/.test(provider)) throw new BadRequestException();
    const secret = process.env[`OFFERWALL_SECRET_${provider.toUpperCase()}`];
    if (!secret) throw new ForbiddenException('unknown provider');

    const { user_id, tx_id, revenue_usd, sig, status } = q;
    if (!UUID.test(user_id || '') || !tx_id || !revenue_usd || !sig) throw new BadRequestException();

    // عدّل صيغة التوقيع حسب توثيق كل مزود
    const expected = createHmac('sha256', secret).update(`${user_id}|${tx_id}|${revenue_usd}`).digest('hex');
    const a = Buffer.from(expected);
    const b = Buffer.from(sig);
    if (a.length !== b.length || !timingSafeEqual(a, b)) throw new ForbiddenException('bad signature');

    const revenue = Math.round(parseFloat(revenue_usd) * 1e6);
    if (!Number.isFinite(revenue) || revenue <= 0) throw new BadRequestException();
    const share = Number(process.env.USER_SHARE_PERCENT || 25);
    const payout = Math.floor((revenue * share) / 100);

    if (status === 'reversed') {
      try {
        return await this.wallet.credit(user_id, -payout, 'offer_reversal', `${provider}:rev:${tx_id}`);
      } catch {
        await this.wallet.blockUser(user_id); // سحب الرصيد قبل الاسترجاع = تلاعب
        this.log.warn(`reversal on spent balance, user blocked: ${user_id}`);
        return { blocked: true };
      }
    }
    return this.wallet.credit(user_id, payout, 'offer', `${provider}:${tx_id}`, { revenue });
  }
}
