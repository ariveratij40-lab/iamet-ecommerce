import { Module } from '@nestjs/common';
import { CatalogController } from './catalog/catalog.controller';
import { CatalogService } from './catalog/catalog.service';
import { CheckoutController } from './checkout/checkout.controller';
import { CheckoutService } from './checkout/checkout.service';
import { HealthController } from './health/health.controller';

@Module({
  controllers: [HealthController, CatalogController, CheckoutController],
  providers: [CatalogService, CheckoutService],
})
export class AppModule {}
