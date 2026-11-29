import { describe, expect, it, vi } from 'vitest';

import { MailSyncWorker } from './mail-sync.worker';
import type { MailService } from './mail.service';

/** 只实现 worker 用到的那一个方法。 */
function fakeService(result = { accounts: 2, synced: 2, failed: 0 }) {
  const syncAll = vi.fn(async () => result);
  return { syncAll } as unknown as MailService & { syncAll: typeof syncAll };
}

function fakeConfig(values: Record<string, string>) {
  return { get: <T,>(key: string) => values[key] as T | undefined };
}

describe('MailSyncWorker', () => {
  it('默认关闭：没有显式打开就不起定时器', () => {
    const service = fakeService();
    const worker = new MailSyncWorker(
      service,
      fakeConfig({}) as never,
    );
    worker.onModuleInit();
    expect(service.syncAll).not.toHaveBeenCalled();
    worker.onModuleDestroy();
  });

  it('打开后按间隔调用 syncAll', async () => {
    vi.useFakeTimers();
    try {
      const service = fakeService();
      const worker = new MailSyncWorker(
        service,
        fakeConfig({
          MAIL_SYNC_WORKER_ENABLED: 'true',
          MAIL_SYNC_WORKER_INTERVAL_MS: '300000',
        }) as never,
      );
      worker.onModuleInit();
      await vi.advanceTimersByTimeAsync(300_000);
      expect(service.syncAll).toHaveBeenCalledTimes(1);
      await vi.advanceTimersByTimeAsync(300_000);
      expect(service.syncAll).toHaveBeenCalledTimes(2);
      worker.onModuleDestroy();
      await vi.advanceTimersByTimeAsync(300_000);
      expect(service.syncAll).toHaveBeenCalledTimes(2);
    } finally {
      vi.useRealTimers();
    }
  });

  it('间隔有下限：配得太小也按 5 分钟算', async () => {
    vi.useFakeTimers();
    try {
      const service = fakeService();
      const worker = new MailSyncWorker(
        service,
        fakeConfig({
          MAIL_SYNC_WORKER_ENABLED: 'true',
          MAIL_SYNC_WORKER_INTERVAL_MS: '1000',
        }) as never,
      );
      worker.onModuleInit();
      await vi.advanceTimersByTimeAsync(60_000);
      expect(service.syncAll).not.toHaveBeenCalled();
      await vi.advanceTimersByTimeAsync(240_000);
      expect(service.syncAll).toHaveBeenCalledTimes(1);
      worker.onModuleDestroy();
    } finally {
      vi.useRealTimers();
    }
  });
});
