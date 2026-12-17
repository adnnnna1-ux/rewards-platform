import { Body, Controller, Get, Param, ParseUUIDPipe, Post, Query, Req, UseGuards } from '@nestjs/common';
import { SkipThrottle, Throttle } from '@nestjs/throttler';
import { IsIn, IsInt, IsOptional, IsString, Length, Max, Min } from 'class-validator';
import { AuthService } from './auth.service';
import { AdminGuard, JwtGuard } from './guards';
import { PostbackService } from './postback.service';
import { WITHDRAW_METHODS, WalletService } from './wallet.service';

class LoginDto {
  @IsString() @Length(20, 4000) idToken: string;
  @IsString() @Length(8, 128) deviceId: string;
}
class RefreshDto {
  @IsString() @Length(20, 200) refreshToken: string;
}
class WithdrawDto {
  @IsInt() @Min(1) @Max(1_000_000_000) amountMicro: number;
  @IsIn(WITHDRAW_METHODS) method: string;
  @IsString() @Length(5, 40) destination: string;
}
class ExchangeRateDto {
  @IsInt() @Min(500) @Max(10000) usdToIqd: number;
}
class NoteDto {
  @IsOptional() @IsString() @Length(0, 200) note?: string;
}

@Controller('auth')
export class AuthController {
  constructor(private auth: AuthService) {}

  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Post('login')
  login(@Body() d: LoginDto) { return this.auth.login(d.idToken, d.deviceId); }

  @Throttle({ default: { limit: 20, ttl: 60000 } })
  @Post('refresh')
  refresh(@Body() d: RefreshDto) { return this.auth.refresh(d.refreshToken); }
}

@Controller()
@UseGuards(JwtGuard)
export class UserController {
  constructor(private wallet: WalletService) {}

  @Get('me')
  me(@Req() req: any) { return this.wallet.me(req.userId); }

  @Get('config')
  config(@Req() req: any) { return this.wallet.config(req.userId); }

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

  @Get('admob')
  async admob(@Req() req: any) {
    await this.pb.admob(req.originalUrl.split('?')[1] || '');
    return 'OK';
  }

  @Get('offerwall/:provider')
  async offerwall(@Param('provider') provider: string, @Query() q: Record<string, string>) {
    await this.pb.offerwall(provider, q);
    return 'OK';
  }
}

@Controller('admin')
@UseGuards(AdminGuard)
export class AdminController {
  constructor(private wallet: WalletService) {}

  @Get('withdrawals')
  list(@Query('status') status = 'pending') { return this.wallet.listByStatus(status); }

  @Get('settings')
  settings() { return this.wallet.adminSettings(); }

  @Post('settings/exchange-rate')
  updateExchangeRate(@Body() d: ExchangeRateDto) { return this.wallet.updateExchangeRate(d.usdToIqd); }

  @Post('withdrawals/:id/approve')
  approve(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.approve(id); }

  @Post('withdrawals/:id/paid')
  paid(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.markPaid(id); }

  @Post('withdrawals/:id/reject')
  reject(@Param('id', ParseUUIDPipe) id: string, @Body() d: NoteDto) { return this.wallet.reject(id, d.note); }

  @Post('users/:id/block')
  block(@Param('id', ParseUUIDPipe) id: string) { return this.wallet.blockUser(id); }
}
