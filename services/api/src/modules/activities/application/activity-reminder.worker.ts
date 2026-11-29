import {
  Inject,
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

import { ActivitiesService } from './activities.service';

/**
 * 到期提醒的进程内派发。
 *
 * 原先派发只留给外部 cron 调 `POST /activities/reminders/dispatch`，
 * 那条路需要管理员凭据（`x-admin-key` / `ADMIN_USER_IDS`）；部署里没配时
 * 提醒会一直停在 `pending`，看起来像"提醒功能坏了"。
 *
 * 多副本安全由 `dispatchDue` 自己保证：`claimDue` 用
 * `FOR UPDATE SKIP LOCKED` 原子抢占 `pending → sending`，因此多个副本
 * （甚至进程内 worker 与外部 cron 并存）同时跑也不会重复发。
 *
 * ```
 * ACTIVITY_REMINDER_WORKER_ENABLED=true    # 打开（默认 false）
 * ACTIVITY_REMINDER_WORKER_INTERVAL_MS=60000  # 间隔，默认 1 分钟，最小 30 秒
 * ```
 */
@Injectable()
export class ActivityReminderWorker implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(ActivityReminderWorker.name);
  private timer: NodeJS.Timeout | null = null;

  constructor(
    @Inject(ActivitiesService) private readonly service: ActivitiesService,
    @Inject(ConfigService) private readonly config: ConfigService,
  ) {}

  onModuleInit(): void {
    if (this.config.get<string>('ACTIVITY_REMINDER_WORKER_ENABLED') !== 'true') {
      return;
    }

    const configured = Number(
      this.config.get<string>('ACTIVITY_REMINDER_WORKER_INTERVAL_MS') ?? 60_000,
    );
    const intervalMs = Number.isFinite(configured)
      ? Math.max(30_000, configured)
      : 60_000;

    this.timer = setInterval(() => {
      void this.service
        .dispatchDue()
        .then((result) => {
          if (result.sent > 0 || result.failed > 0) {
            this.logger.log(
              `提醒派发：抢占 ${result.claimed}，送达 ${result.sent}，失败 ${result.failed}，取消 ${result.cancelled}`,
            );
          }
        })
        .catch((error: unknown) => {
          this.logger.warn(
            `提醒派发失败：${error instanceof Error ? error.message : String(error)}`,
          );
        });
    }, intervalMs);
    this.timer.unref();

    this.logger.log(`提醒派发已启用，间隔 ${Math.round(intervalMs / 1000)} 秒`);
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }
}
