import { Worker } from 'bullmq';
import { parseRedisUrl } from './connection';
import { QUEUE_NAMES, processInvoicePaid, type PointsJobData } from './processors';

const connection = parseRedisUrl(process.env.REDIS_URL);

const workers = [
  new Worker<PointsJobData>(
    QUEUE_NAMES.invoices,
    async (job) => {
      if (job.name === 'invoice.paid') {
        return processInvoicePaid(job.data);
      }
      return { skipped: job.name };
    },
    { connection, concurrency: Number(process.env.WORKER_CONCURRENCY ?? 4) },
  ),
];

for (const worker of workers) {
  worker.on('completed', (job) => console.log(`[worker] ${worker.name} completado: ${job.id}`));
  worker.on('failed', (job, error) =>
    console.error(`[worker] ${worker.name} falló: ${job?.id ?? 'sin id'}`, error),
  );
}

console.log(
  `[worker] escuchando ${workers.map((w) => w.name).join(', ')} en ${connection.host}:${connection.port}`,
);

async function shutdown(signal: string): Promise<void> {
  console.log(`[worker] ${signal} recibido, cerrando colas`);
  await Promise.all(workers.map((worker) => worker.close()));
  process.exit(0);
}

process.on('SIGTERM', () => void shutdown('SIGTERM'));
process.on('SIGINT', () => void shutdown('SIGINT'));
