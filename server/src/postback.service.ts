import { BadRequestException, ForbiddenException, Injectable, Logger } from '@nestjs/common';
import { createHmac, timingSafeEqual } from 'crypto';
import { WalletService, getUserSharePercent } from './wallet.service';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const REVENUE_RE = /^\d+(?:\.\d+)?$/;

type ParamMap = { user: string; tx: string; revenue: string; sig: string; status: string };

interface Provider {
  id: string;
  name: string;
  url: string | null;
  secret: string;
  map: ParamMap;
  sigMode: 'concat' | 'query';
  reversal: string[];
}

const DEFAULT_MAP: ParamMap = { user: 'user_id', tx: 'tx_id', revenue: 'revenue_usd', sig: 'sig', status: 'status' };

const str = (v: unknown) => (typeof v === 'string' ? v : '');

/**
 * مزودو العروض/الاستبيانات يُضافون بمتغيرات بيئة فقط (لا تغيير بالكود):
 *   OFFERWALL_<ID>_ENABLED=true   (لا يُفعّل إلا بعد موافقة كتابية من المزود على الحوافز النقدية في العراق)
 *   OFFERWALL_<ID>_SECRET=...
 *   OFFERWALL_<ID>_NAME=...        اسم العرض بالتطبيق
 *   OFFERWALL_<ID>_URL=https://...{user_id}...   رابط فتح العرض (يحتوي {user_id})
 *   OFFERWALL_<ID>_PARAMS={"user":"subId","tx":"transId","revenue":"payout","sig":"hash","status":"status"}
 *   OFFERWALL_<ID>_SIG_MODE=concat|query
 *   OFFERWALL_<ID>_REVERSAL_VALUES=reversed,2
 * <ID> حروف وأرقام فقط. لا يوجد مسار مكافأة نقدية من AdMob (docs/PRODUCT_SPEC.md).
 */
@Injectable()
export class PostbackService {
  private log = new Logger('Postback');

  constructor(private wallet: WalletService) {}

  private provider(id: string): Provider | null {
    if (!/^[a-z0-9]+$/.test(id)) return null;
    const P = id.toUpperCase();
    const env = (k: string) => process.env[`OFFERWALL_${P}_${k}`];
    const secret = env('SECRET');
    if (env('ENABLED') !== 'true' || !secret) return null;

    let map = DEFAULT_MAP;
    const raw = env('PARAMS');
    if (raw) {
      try {
        map = { ...DEFAULT_MAP, ...JSON.parse(raw) };
      } catch {
        this.log.error(`invalid PARAMS json for provider ${id}`);
        return null;
      }
    }
    return {
      id,
      name: env('NAME') || id,
      url: env('URL') || null,
      secret,
      map,
      sigMode: env('SIG_MODE') === 'query' ? 'query' : 'concat',
      reversal: (env('REVERSAL_VALUES') || 'reversed').split(',').map((s) => s.trim()).filter(Boolean),
    };
  }

  /** المزودون المفعّلون مع رابط فتح العرض الخاص بالمستخدم (HTTPS فقط). */
  listProviders(userId: string) {
    const ids = new Set<string>();
    for (const k of Object.keys(process.env)) {
      const m = /^OFFERWALL_([A-Z0-9]+)_ENABLED$/.exec(k);
      if (m) ids.add(m[1].toLowerCase());
    }
    const out: { id: string; name: string; url: string }[] = [];
    for (const id of ids) {
      const p = this.provider(id);
      if (!p || !p.url || !p.url.startsWith('https://')) continue;
      out.push({ id: p.id, name: p.name, url: p.url.split('{user_id}').join(encodeURIComponent(userId)) });
    }
    return out;
  }

  async offerwall(providerId: string, q: Record<string, unknown>, rawQuery: string) {
    const p = this.provider(providerId.toLowerCase());
    if (!p) throw new ForbiddenException('unknown provider');
    const m = p.map;

    const userId = str(q[m.user]);
    const txId = str(q[m.tx]);
    const revenueStr = str(q[m.revenue]);
    const sig = str(q[m.sig]);
    const status = str(q[m.status]);
    if (!UUID.test(userId) || !txId || txId.length > 120 || !REVENUE_RE.test(revenueStr) || !sig) {
      throw new BadRequestException();
    }

    const message =
      p.sigMode === 'query'
        ? rawQuery.split('&').filter((kv) => !kv.startsWith(`${m.sig}=`)).join('&')
        : `${userId}|${txId}|${revenueStr}`;
    const expected = createHmac('sha256', p.secret).update(message).digest('hex');
    const a = Buffer.from(expected);
    const b = Buffer.from(sig.toLowerCase());
    if (a.length !== b.length || !timingSafeEqual(a, b)) throw new ForbiddenException('bad signature');

    // حدود المبلغ: أي رقم خارج الحد يُرفض ولا يُحتسب
    const revenue = Math.round(Number(revenueStr) * 1e6);
    const maxRevenue = Number(process.env.MAX_OFFER_REVENUE_MICRO || 50_000_000);
    if (!Number.isFinite(revenue) || revenue <= 0 || revenue > maxRevenue) throw new BadRequestException('amount out of bounds');

    const share = getUserSharePercent();
    const payout = Math.floor((revenue * share) / 100);

    if (p.reversal.includes(status)) {
      try {
        // الاسترجاع = قيد تعويضي جديد، ولا تُعدّل القيود القديمة
        return await this.wallet.credit(userId, -payout, 'offer_reversal', `${p.id}:rev:${txId}`);
      } catch (e) {
        if (e instanceof BadRequestException) {
          await this.wallet.blockUser(userId); // صرف الرصيد قبل الاسترجاع = تلاعب
          this.log.warn(`reversal on spent balance, user blocked: ${userId}`);
          return { blocked: true };
        }
        throw e;
      }
    }
    return this.wallet.credit(userId, payout, 'offer', `${p.id}:${txId}`, { revenue, sharePercent: share });
  }
}
