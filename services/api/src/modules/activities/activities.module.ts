/**
 * 校园活动 · 模块装配（路由 `/activities`）
 *
 * 依赖：
 *   · `MailModule`         —— 复用只读 IMAP 归一结果（`MAIL_MESSAGE_REPOSITORY`）
 *   · `WechatModule`       —— 复用单篇公众号抓取/解析（`WechatArticleService`）
 *   · `NotificationModule` —— 严格站内信端口（失败必须抛出，提醒才能回退重试）
 *   · `IdempotencyModule`  —— POST 的 `Idempotency-Key`
 *
 * 提醒派发有两条路，都保留：
 *   · 外部 cron 调 `POST /activities/reminders/dispatch`（需要管理员凭据）；
 *   · 进程内 `ActivityReminderWorker`（`ACTIVITY_REMINDER_WORKER_ENABLED=true`）。
 * 后者是为了在没配管理员凭据的部署里提醒也能真的发出去；重复定时无害，
 * 因为 `dispatchDue` 用 `FOR UPDATE SKIP LOCKED` 原子抢占。
 * 仍然**不**引入 `@nestjs/schedule`：只用一个显式开关的 `setInterval`。
 */

import { Module } from "@nestjs/common";

import { IdempotencyModule } from "../../common/idempotency/idempotency.module";
import { MailModule } from "../mail/mail.module";
import { NotificationModule } from "../notifications/notifications.module";
import { WechatModule } from "../wechat/wechat.module";
import { ActivitiesController } from "./activities.controller";
import { ActivitiesService } from "./application/activities.service";
import { OfficialSyncService } from "./application/official-sync.service";
import { ActivityReminderWorker } from "./application/activity-reminder.worker";
import {
  OfficialSyncAdminController,
  OfficialSyncWorker,
} from "./application/official-sync.worker";
import { ActivityPrismaRepository } from "./data/activity.prisma-repository";
import { ActivityReminderPrismaRepository } from "./data/activity-reminder.prisma-repository";
import {
  ACTIVITY_CLOCK,
  ACTIVITY_REMINDER_REPOSITORY,
  ACTIVITY_REPOSITORY,
} from "./domain/activities.domain";

@Module({
  imports: [IdempotencyModule, MailModule, WechatModule, NotificationModule],
  controllers: [ActivitiesController, OfficialSyncAdminController],
  providers: [
    ActivitiesService,
    ActivityReminderWorker,
    OfficialSyncService,
    OfficialSyncWorker,
    ActivityPrismaRepository,
    { provide: ACTIVITY_REPOSITORY, useExisting: ActivityPrismaRepository },
    ActivityReminderPrismaRepository,
    {
      provide: ACTIVITY_REMINDER_REPOSITORY,
      useExisting: ActivityReminderPrismaRepository,
    },
    { provide: ACTIVITY_CLOCK, useValue: { now: () => new Date() } },
  ],
  exports: [ActivitiesService],
})
export class ActivitiesModule {}
