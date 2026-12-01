import type { NextRequest } from 'next/server';

export const dynamic = 'force-dynamic';

const API_BASE = process.env.INTERNAL_API_URL ?? 'http://127.0.0.1:4000';

/**
 * El navegador llama a /api/* en el mismo origen y Next reenvía a la API.
 * En el VPS esta ruta la resuelve global_nginx; en la vista previa la resuelve
 * este proxy, de modo que el celular y la computadora no necesitan alcanzar
 * el puerto interno de la API.
 */
async function proxy(request: NextRequest, context: { params: Promise<{ path: string[] }> }) {
  const { path } = await context.params;
  const target = `${API_BASE}/api/${path.join('/')}${request.nextUrl.search}`;

  const headers = new Headers();
  const contentType = request.headers.get('content-type');
  if (contentType) headers.set('content-type', contentType);

  const hasBody = !['GET', 'HEAD'].includes(request.method);
  const body = hasBody ? await request.text() : undefined;

  try {
    const response = await fetch(target, {
      method: request.method,
      headers,
      body,
      cache: 'no-store',
    });
    return new Response(await response.text(), {
      status: response.status,
      headers: {
        'content-type': response.headers.get('content-type') ?? 'application/json',
        'cache-control': 'no-store',
      },
    });
  } catch {
    return Response.json(
      { message: 'La API no está disponible', target },
      { status: 502 },
    );
  }
}

export const GET = proxy;
export const POST = proxy;
export const PUT = proxy;
export const PATCH = proxy;
export const DELETE = proxy;
