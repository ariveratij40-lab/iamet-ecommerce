export const dynamic = 'force-dynamic';

export function GET() {
  return Response.json({
    status: 'ok',
    service: 'ecom-web',
    version: process.env.IMAGE_TAG ?? 'dev',
  });
}
