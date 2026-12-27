import { BadRequestException, Body, Controller, Get, Param, ParseUUIDPipe, Post, Req, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { IsInt, IsString, IsUrl, Length, Max, Min } from 'class-validator';
import { randomUUID } from 'crypto';
import { DbService } from './db.service';
import { AdminGuard, JwtGuard } from './guards';
import { WalletService, getUserSharePercent } from './wallet.service';

class TaskDto {
  @IsString() @Length(3, 120) title: string;
  @IsUrl({ protocols: ['https'], require_protocol: true }) url: string;
  @IsInt() @Min(100) @Max(1_000_000) priceIqd: number;
  @IsInt() @Min(1) @Max(100_000) maxCompletions: number;
}
class ProofDto {
  @IsString() @Length(3, 500) proof: string;
}

@Controller('tasks')
@UseGuards(JwtGuard)
export class TasksController {
  constructor(private db: DbService) {}

  @Get()
  async list(@Req() req: any) {
    const r = await this.db.query(
      `select t.id, t.title, t.url, t.price_iqd, s.status from direct_tasks t
       left join task_submissions s on s.task_id=t.id and s.user_id=$1
       where s.id is not null or (t.active and t.max_completions >
         (select count(*) from task_submissions x where x.task_id=t.id and x.status<>'rejected'))
       order by t.created_at desc limit 50`,
      [req.userId],
    );
    const share = getUserSharePercent();
    return r.rows.map((t: any) => ({
      id: t.id, title: t.title, url: t.url, status: t.status,
      rewardIqd: Math.floor((t.price_iqd * share) / 100),
    }));
  }

  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Post(':id/submit')
  submit(@Req() req: any, @Param('id', ParseUUIDPipe) id: string, @Body() d: ProofDto) {
    return this.db.tx(async (c) => {
      // قفل صف المهمة يمنع تجاوز العدد المطلوب عند الإرسال المتزامن
      const t = await c.query('select max_completions from direct_tasks where id=$1 and active for update', [id]);
      if (!t.rowCount) throw new BadRequestException('task unavailable');
      const n = await c.query("select count(*)::int as n from task_submissions where task_id=$1 and status<>'rejected'", [id]);
      if (n.rows[0].n >= t.rows[0].max_completions) throw new BadRequestException('task unavailable');
      const r = await c.query(
        `insert into task_submissions(id, task_id, user_id, proof) values ($1,$2,$3,$4)
         on conflict (task_id, user_id) do nothing`,
        [randomUUID(), id, req.userId, d.proof],
      );
      if (!r.rowCount) throw new BadRequestException('already submitted');
      return { status: 'pending' };
    });
  }
}

@Controller('admin')
@UseGuards(AdminGuard)
export class AdminTasksController {
  constructor(private db: DbService, private wallet: WalletService) {}

  @Post('tasks')
  async create(@Body() d: TaskDto) {
    const id = randomUUID();
    await this.db.query(
      'insert into direct_tasks(id, title, url, price_iqd, max_completions) values ($1,$2,$3,$4,$5)',
      [id, d.title, d.url, d.priceIqd, d.maxCompletions],
    );
    return { id };
  }

  @Post('tasks/:id/close')
  async close(@Param('id', ParseUUIDPipe) id: string) {
    await this.db.query('update direct_tasks set active=false where id=$1', [id]);
    return { id, active: false };
  }

  @Get('task-submissions')
  async pending() {
    const r = await this.db.query(
      `select s.id, s.user_id, s.proof, s.created_at, t.title, t.price_iqd
       from task_submissions s join direct_tasks t on t.id=s.task_id
       where s.status='pending' order by s.created_at limit 200`,
      [],
    );
    return r.rows;
  }

  @Post('task-submissions/:id/approve')
  async approve(@Param('id', ParseUUIDPipe) id: string) {
    const { usdToIqd } = await this.wallet.getSettings();
    if (!usdToIqd) throw new BadRequestException('exchange rate missing');
    return this.db.tx(async (c) => {
      const r = await c.query(
        `update task_submissions s set status='approved' from direct_tasks t
         where s.id=$1 and s.status='pending' and t.id=s.task_id returning s.user_id, t.price_iqd`,
        [id],
      );
      if (!r.rowCount) throw new BadRequestException('invalid state');
      const { user_id, price_iqd } = r.rows[0];
      const amount = Math.floor(((price_iqd / usdToIqd) * 1_000_000 * getUserSharePercent()) / 100);
      const res = await this.wallet.post(c, user_id, amount, 'task', `task:${id}`, { id });
      // رمي الخطأ يلغي الاعتماد إذا لم يُضف الرصيد (مثلاً حساب موقوف)
      if (!res.applied) throw new BadRequestException(res.reason);
      return { id, status: 'approved', amountMicro: amount };
    });
  }

  @Post('task-submissions/:id/reject')
  async reject(@Param('id', ParseUUIDPipe) id: string) {
    const r = await this.db.query("update task_submissions set status='rejected' where id=$1 and status='pending'", [id]);
    if (!r.rowCount) throw new BadRequestException('invalid state');
    return { id, status: 'rejected' };
  }
}
