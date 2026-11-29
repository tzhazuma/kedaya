import {
  Inject,
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

import { MailService } from './mail.service';

/**
 * 校园邮箱定时同步。
 *
 * 之前只有 `POST /mail/sync` 这一条手动路径：用户不开 App 就永远不会拉新邮件，
 * 而「自动发现活动通知」正是这个模块的卖点。这里按固定间隔遍历所有 active 账号
 * 拉一次，失败只记日志、不重试风暴（下一轮自然会再试）。
 *
 * 与 `OfficialSyncWorker` 同样的取舍：区间由配置控制，默认 **关闭**，
 * 免得测试/本地环境悄悄发出对外 IMAP 连接。
 *
 * ```
 * MAIL_SYNC_WORKER_ENABLED=true       # 打开（默认 false）
 * MAIL_SYNC_WORKER_INTERVAL_MS=1800000  # 间隔，默认 30 分钟，最小 5 分钟
 * ```
 */
@Injectable()
export class MailSyncWorker implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(MailSyncWorker.name);
  private timer: NodeJS.Timeout | null = null;

  constructor(
    @Inject(MailService) private readonly service: MailService,
    @Inject(ConfigService) private readonly config: ConfigService,
  ) {}

  onModuleInit(): void {
    if (this.config.get<string>('MAIL_SYNC_WORKER_ENABLED') !== 'true') return;

    const configured = Number(
      this.config.get<string>('MAIL_SYNC_WORKER_INTERVAL_MS') ?? 1_800_000,
    );
    const intervalMs = Number.isFinite(configured)
      ? Math.max(300_000, configured)
      : 1_800_000;

    this.timer = setInterval(() => {
      void this.service
        .syncAll()
        .then((result) => {
          if (result.accounts > 0) {
            this.logger.log(
              `邮箱定时同步：账号 ${result.accounts}，成功 ${result.synced}，失败 ${result.failed}`,
            );
          }
        })
        .catch((error: unknown) => {
          this.logger.warn(
            `邮箱定时同步失败：${error instanceof Error ? error.message : String(error)}`,
          );
        });
    }, intervalMs);
    this.timer.unref();

    this.logger.log(`邮箱定时同步已启用，间隔 ${Math.round(intervalMs / 60000)} 分钟`);
  }

  onModuleDestroy(): void {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }
}
