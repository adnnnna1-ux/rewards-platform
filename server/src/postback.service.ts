import { ForbiddenException, BadRequestException, Injectable, Logger } from '@nestjs/common';
import { createHmac, timingSafeEqual } from 'crypto';
import { WalletService } from './wallet.service';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Postback لمزودي العروض والاستبيانات فقط.
 * لا يوجد مسار مكافأة نقدية من AdMob (انظر docs/PRODUCT_SPEC.md).
 * لا تضف مزوداً إلا بعد توثيق موافقته على الحوافز النقدية وتغطيته للعراق.
 */
@Injectable()
export class PostbackService {
  private log = new Logger('Postback');

  constructor(private wallet: WalletService) {}

  async offerwall(provider: string, q: Record<string, string>) {
    if (!/^[a-z0-9_]+$/.test(provider)) throw new BadRequestException();
    const secret = process.env[`OFFERWALL_SECRET_${provider.toUpperCase()}`];
    if (!secret) throw new ForbiddenException('unknown provider');

    const { user_id, tx_id, revenue_usd, sig, status } = q;
    if (!UUID.test(user_id || '') || !tx_id || tx_id.length > 120 || !revenue_usd || !sig) {
      throw new BadRequestException();
    }

    // عدّل صيغة التوقيع حسب توثيق كل مزود
    const expected = createHmac('sha256', secret).update(`${user_id}|${tx_id}|${revenue_usd}`).digest('hex');
    const a = Buffer.from(expected);
    const b = Buffer.from(sig);
    if (a.length !== b.length || !timingSafeEqual(a, b)) throw new ForbiddenException('bad signature');

    // حدود المبلغ: أي رقم خارج الحد يُرفض ولا يُحتسب
    const revenue = Math.round(parseFloat(revenue_usd) * 1e6);
    const maxRevenue = Number(process.env.MAX_OFFER_REVENUE_MICRO || 50_000_000);
    if (!Number.isFinite(revenue) || revenue <= 0 || revenue > maxRevenue) throw new BadRequestException('amount out of bounds');

    const share = Number(process.env.USER_SHARE_PERCENT || 30);
    const payout = Math.floor((revenue * share) / 100);

    if (status === 'reversed') {
      try {
        // الاسترجاع = قيد تعويضي جديد، ولا تُعدّل القيود القديمة
        return await this.wallet.credit(user_id, -payout, 'offer_reversal', `${provider}:rev:${tx_id}`);
      } catch {
        await this.wallet.blockUser(user_id); // صرف الرصيد قبل الاسترجاع = تلاعب
        this.log.warn(`reversal on spent balance, user blocked: ${user_id}`);
        return { blocked: true };
      }
    }
    return this.wallet.credit(user_id, payout, 'offer', `${provider}:${tx_id}`, { revenue });
  }
}
