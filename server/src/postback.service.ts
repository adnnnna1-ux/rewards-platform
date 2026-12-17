import { ForbiddenException, BadRequestException, Injectable, Logger } from '@nestjs/common';
import { createHmac, timingSafeEqual } from 'crypto';
import { DbService } from './db.service';
import { WalletService } from './wallet.service';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

@Injectable()
export class PostbackService {
  private log = new Logger('Postback');

  constructor(private db: DbService, private wallet: WalletService) {}

  /**
   * Cash payouts for AdMob rewarded ads are deliberately disabled.
   * Do not turn this into a cash-reward path. Use only providers whose
   * written terms explicitly permit cash incentives and Iraq traffic.
   */
  async admob(_rawQuery: string) {
    throw new ForbiddenException(
      'AdMob cash rewards are disabled. Use an approved cash-incentive provider.',
    );
  }

  /** Provider-specific offerwall callback. Adapt signature mapping per provider docs. */
  async offerwall(provider: string, q: Record<string, string>) {
    if (!/^[a-z0-9_]+$/.test(provider)) throw new BadRequestException();
    const secret = process.env[`OFFERWALL_SECRET_${provider.toUpperCase()}`];
    if (!secret) throw new ForbiddenException('unknown provider');

    const { user_id, tx_id, revenue_usd, sig, status } = q;
    if (!UUID.test(user_id || '') || !tx_id || !revenue_usd || !sig) {
      throw new BadRequestException();
    }

    // Replace this canonical string with the exact provider-specific signed payload.
    const expected = createHmac('sha256', secret)
      .update(`${user_id}|${tx_id}|${revenue_usd}`)
      .digest('hex');
    const a = Buffer.from(expected, 'utf8');
    const b = Buffer.from(sig, 'utf8');
    if (a.length !== b.length || !timingSafeEqual(a, b)) {
      throw new ForbiddenException('bad signature');
    }

    const revenueNumber = Number(revenue_usd);
    if (!Number.isFinite(revenueNumber) || revenueNumber <= 0 || revenueNumber > 10000) {
      throw new BadRequestException('invalid revenue');
    }
    const revenue = Math.round(revenueNumber * 1_000_000);
    const share = Number(process.env.USER_SHARE_PERCENT || 30);
    if (!Number.isInteger(share) || share < 1 || share > 100) {
      throw new BadRequestException('invalid user share configuration');
    }
    const payout = Math.floor((revenue * share) / 100);

    if (status === 'reversed') {
      try {
        return await this.wallet.credit(
          user_id,
          -payout,
          'offer_reversal',
          `${provider}:rev:${tx_id}`,
        );
      } catch {
        await this.wallet.blockUser(user_id);
        this.log.warn(`reversal on spent balance: ${user_id}`);
        return { blocked: true };
      }
    }

    return this.wallet.credit(user_id, payout, 'offer', `${provider}:${tx_id}`, {
      revenue,
      provider,
    });
  }
}
