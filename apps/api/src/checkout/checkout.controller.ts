import { Body, Controller, Post, UsePipes } from '@nestjs/common';
import { checkoutQuoteSchema, type CheckoutQuoteInput } from '@ecom/shared';
import { ZodValidationPipe } from '../common/zod-validation.pipe';
import { CheckoutService } from './checkout.service';

@Controller('checkout')
export class CheckoutController {
  constructor(private readonly checkout: CheckoutService) {}

  @Post('quote')
  @UsePipes(new ZodValidationPipe(checkoutQuoteSchema))
  quote(@Body() body: CheckoutQuoteInput) {
    return this.checkout.quote(body, body.availablePoints);
  }
}
