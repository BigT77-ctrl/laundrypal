import { Body, Controller, Get, Param, Patch, Query } from '@nestjs/common';
import { OrdersService } from './orders.service';

@Controller()
export class OrdersController {
  constructor(private readonly ordersService: OrdersService) {}

  @Get('orders')
  listOrders(
    @Query('role') role?: string,
    @Query('customer') customer?: string,
  ) {
    return this.ordersService.listOrders(role, customer);
  }

  @Patch('orders/:id/status')
  updateStatus(@Param('id') id: string, @Body('status') status: string) {
    return this.ordersService.updateStatus(id, status);
  }

  @Get('tracking/:orderId')
  getLocation(@Param('orderId') orderId: string) {
    return this.ordersService.getLocation(orderId);
  }

  @Patch('tracking/:orderId')
  updateLocation(
    @Param('orderId') orderId: string,
    @Body('latitude') latitude: unknown,
    @Body('longitude') longitude: unknown,
  ) {
    return this.ordersService.updateLocation(orderId, latitude, longitude);
  }
}
