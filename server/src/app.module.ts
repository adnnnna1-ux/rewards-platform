import { Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { AuthService } from './auth.service';
import { AdminController, AuthController, PostbackController, UserController } from './controllers';
import { DbService } from './db.service';
import { AdminGuard, JwtGuard } from './guards';
import { PlayIntegrityService } from './play-integrity.service';
import { PostbackService } from './postback.service';
import { AdminTasksController, TasksController } from './tasks.controller';
import { WalletService } from './wallet.service';

@Module({
  imports: [
    ThrottlerModule.forRoot([{ ttl: 60000, limit: 60 }]),
    JwtModule.register({ global: true, secret: process.env.JWT_SECRET, signOptions: { expiresIn: '15m' } }),
  ],
  controllers: [AuthController, UserController, PostbackController, AdminController, TasksController, AdminTasksController],
  providers: [
    DbService, WalletService, AuthService, PlayIntegrityService, PostbackService, JwtGuard, AdminGuard,
    { provide: APP_GUARD, useClass: ThrottlerGuard },
  ],
})
export class AppModule {}
