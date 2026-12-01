import { Controller, Get } from '@nestjs/common';

const startedAt = Date.now();

@Controller()
export class HealthController {
  @Get('health')
  health() {
    return {
      status: 'ok',
      service: 'ecom-api',
      version: process.env.IMAGE_TAG ?? 'dev',
      uptimeSeconds: Math.round((Date.now() - startedAt) / 1000),
    };
  }
}
