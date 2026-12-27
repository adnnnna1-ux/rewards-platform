import { Body, Controller, Get, Param, ParseUUIDPipe, Post, Query, Req, UseGuards } from '@nestjs/common';
import { SkipThrottle, Throttle } from '@nestjs/throttler';
import { IsIn, IsInt, IsOptional, IsString, Length, Max, Min } from 'class-validator';
import { AuthService } from './auth.service';
import { AdminGuard, JwtGuard } from './guards';
import { PostbackService } from './postback.service';
import { MAX_USD_TO_IQD, MIN_USD_TO_IQD, WITHDRAW_METHODS, WalletService } from './wallet.service';

class LoginDto {
  @IsString() @Length(20, 4000) idToken: string;
  @IsString() @Length(8, 128) deviceId: string;
  @IsOptional() @IsString() @Length(20, 4000) integrityToken?: string;
}
class RefreshDto {
  @IsString() @Length(20, 200) refreshToken: string;
}
class WithdrawDto {
  @IsInt() @Min(1) @Max(1_000_000_000) amountMicro: number;
  @IsIn(WITHDRAW_METHODS) method: string;
  @IsString() @Length(5, 40) destination: string;
}
class NoteDto {
  @IsOptional() @IsString() @Length(0, 200) note?: string;
}
class ExchangeRateDto {
  @IsInt() @Min(MIN_USD_TO_IQD) @Max(MAX_USD_TO_IQD) usdToIqd: number;
}

@Controller('auth')
export class AuthController {
  constructor(private auth: AuthService) {}

  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Post('login')
  login(@Body() d: LoginDto) { return this.auth.login(d.idToken, d.deviceId, d.integrityToken); }

  @Throttle({ default: { limit: 20, ttl: 60000 } })
  @Post('refresh')
  refresh(@Body() d: RefreshDto) { return this.auth.refresh(d.refreshToken); }
}

@Controller()
@UseGuards(JwtGuard)
export class UserController {
  constructor(private wallet: WalletService, private pb: PostbackService) {}

  @Get('me')
  me(@Req() req: any) { return this.wallet.me(req.userId); }

  @Get('config')
  config() { return this.wallet.config(); }

  @Get('offerwalls')
  offerwalls(@Req() req: any) { return this.pb.listProviders(req.userId); }

  @Throttle({ default: { limit: 3, ttl: 60000 } })
  @Post('withdrawals')
  withdraw(@Req() req: any, @Body() d: WithdrawDto) {
    return this.wallet.requestWithdrawal(req.userId, d.amountMicro, d.method, d.destination);
  }

  @Get('withdrawals')
  mine(@Req() req: any) { return this.wallet.listMine(req.userId); }
}

@Controller('postback')
@SkipThrottle()
export class PostbackController {
  constructor(private pb: PostbackService) {}

  @Get('offerwall/:provider')
  async offerwall(@Param('provider') provider: string, @Query() q: Record<string, unknown>, @Req() req: any) {
    await this.pb.offerwall(provider, q, String(req.originalUrl).split('?')[1] || '');
    return 'OK';
  }
}

@Controller('health')
@SkipThrottle()
export class HealthController {
  constructor(private wallet: WalletService) {}

  @Get()
  check() { return this.wallet.ping(); }
}

@Controller('admin')
@UseGuards(AdminGuard)
export class AdminController {
  constructor(private wallet: WalletService) {}

  @Get('stats')
  stats() { return this.wallet.getStats(); }

  @Get('settings')
  settings() { return this.wallet.getSettings(); }

  @Post('settings/exchange-rate')
  updateExchangeRate(@Body() d: ExchangeRateDto) { return this.wallet.updateExchangeRate(d.usdToIqd); }

  @Get('withdrawals')
  list(@Query('status') status = 'pending') { return this.wallet.listByStatus(status); }

  @Post('withdrawals/:id/approve')
  approve(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.approve(id); }

  @Post('withdrawals/:id/paid')
  paid(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.markPaid(id); }

  @Post('withdrawals/:id/reject')
  reject(@Param('id', ParseUUIDPipe) id: string, @Body() d: NoteDto) { return this.wallet.reject(id, d.note); }

  @Get('users/:id')
  userDetail(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.getUserDetail(id); }

  @Post('users/:id/block')
  block(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.blockUser(id); }

  @Post('users/:id/unblock')
  unblock(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.unblockUser(id); }

  @Get('ledger')
  ledger(
    @Query('userId', new ParseUUIDPipe({ optional: true })) userId?: string,
    @Query('limit') limit?: string,
  ) {
    return this.wallet.listLedger(userId, limit ? Number(limit) : 100);
  }
}
