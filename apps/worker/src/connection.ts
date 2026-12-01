export interface RedisConnectionOptions {
  host: string;
  port: number;
  password?: string;
  db: number;
  tls?: Record<string, never>;
}

/**
 * Convierte REDIS_URL en las opciones que espera BullMQ, de modo que el
 * contenedor no necesite dependencias extra para interpretar la cadena.
 */
export function parseRedisUrl(rawUrl: string | undefined): RedisConnectionOptions {
  const fallback = 'redis://127.0.0.1:6379/0';
  const url = new URL(rawUrl && rawUrl.trim() !== '' ? rawUrl : fallback);
  const dbSegment = url.pathname.replace('/', '');
  const options: RedisConnectionOptions = {
    host: url.hostname || '127.0.0.1',
    port: url.port ? Number(url.port) : 6379,
    db: dbSegment === '' ? 0 : Number(dbSegment),
  };
  if (url.password) {
    options.password = decodeURIComponent(url.password);
  }
  if (url.protocol === 'rediss:') {
    options.tls = {};
  }
  return options;
}
