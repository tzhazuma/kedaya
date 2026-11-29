import { describe, expect, it, vi } from 'vitest';

import { ActivityReminderWorker } from './activity-reminder.worker';
import type { ActivitiesService } from './activities.service';

function fakeService(result = { claimed: 1, sent: 1, failed: 0, cancelled: 0, reclaimed: 0 }) {
  const dispatchDue = vi.fn(async () => result);
  return { dispatchDue } as unknown as ActivitiesService & { dispatchDue: typeof dispatchDue };
}

function fakeConfig(values: Record<string, string>) {
  return { get: <T,>(key: string) => values[key] as T | undefined };
}

describe('ActivityReminderWorker', () => {
  it('默认关闭：不打开就不起定时器', () => {
    const service = fakeService();
    const worker = new ActivityReminderWorker(service, fakeConfig({}) as never);
    worker.onModuleInit();
    expect(service.dispatchDue).not.toHaveBeenCalled();
    worker.onModuleDestroy();
  });

  it('打开后按间隔派发', async () => {
    vi.useFakeTimers();
    try {
      const service = fakeService();
      const worker = new ActivityReminderWorker(
        service,
        fakeConfig({
          ACTIVITY_REMINDER_WORKER_ENABLED: 'true',
          ACTIVITY_REMINDER_WORKER_INTERVAL_MS: '60000',
        }) as never,
      );
      worker.onModuleInit();
      await vi.advanceTimersByTimeAsync(60_000);
      expect(service.dispatchDue).toHaveBeenCalledTimes(1);
      await vi.advanceTimersByTimeAsync(60_000);
      expect(service.dispatchDue).toHaveBeenCalledTimes(2);
      worker.onModuleDestroy();
      await vi.advanceTimersByTimeAsync(60_000);
      expect(service.dispatchDue).toHaveBeenCalledTimes(2);
    } finally {
      vi.useRealTimers();
    }
  });

  it('间隔有下限：配成 1 秒也按 30 秒算', async () => {
    vi.useFakeTimers();
    try {
      const service = fakeService();
      const worker = new ActivityReminderWorker(
        service,
        fakeConfig({
          ACTIVITY_REMINDER_WORKER_ENABLED: 'true',
          ACTIVITY_REMINDER_WORKER_INTERVAL_MS: '1000',
        }) as never,
      );
      worker.onModuleInit();
      await vi.advanceTimersByTimeAsync(10_000);
      expect(service.dispatchDue).not.toHaveBeenCalled();
      await vi.advanceTimersByTimeAsync(20_000);
      expect(service.dispatchDue).toHaveBeenCalledTimes(1);
      worker.onModuleDestroy();
    } finally {
      vi.useRealTimers();
    }
  });

  it('派发抛错不会把进程带崩', async () => {
    vi.useFakeTimers();
    try {
      const dispatchDue = vi.fn(async () => {
        throw new Error('db down');
      });
      const worker = new ActivityReminderWorker(
        { dispatchDue } as unknown as ActivitiesService,
        fakeConfig({ ACTIVITY_REMINDER_WORKER_ENABLED: 'true' }) as never,
      );
      worker.onModuleInit();
      await vi.advanceTimersByTimeAsync(60_000);
      expect(dispatchDue).toHaveBeenCalledTimes(1);
      worker.onModuleDestroy();
    } finally {
      vi.useRealTimers();
    }
  });
});
