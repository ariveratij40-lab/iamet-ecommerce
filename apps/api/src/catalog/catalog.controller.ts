import { Controller, Get, NotFoundException, Param, Query } from '@nestjs/common';
import { CatalogService } from './catalog.service';

@Controller('catalog')
export class CatalogController {
  constructor(private readonly catalog: CatalogService) {}

  @Get('products')
  list(@Query('q') q?: string, @Query('brand') brand?: string) {
    return { items: this.catalog.search(q, brand) };
  }

  @Get('products/:sku')
  detail(@Param('sku') sku: string) {
    const product = this.catalog.findAvailable(sku);
    if (!product) {
      throw new NotFoundException(`Producto ${sku} no encontrado`);
    }
    return product;
  }
}
