import { Body, Controller, Get, Param, Patch, UseGuards } from '@nestjs/common';
import { OrdersService } from '../orders/orders.service';
import { AdminJwtGuard } from './admin-jwt.guard';

@Controller('admin')
@UseGuards(AdminJwtGuard)
export class AdminController {
  constructor(private readonly ordersService: OrdersService) {}

  @Get('summary')
  getSummary() {
    return this.ordersService.getSummary();
  }

  @Get('orders')
  listOrders() {
    return this.ordersService.listOrders();
  }

  @Patch('orders/:id/status')
  updateOrderStatus(@Param('id') id: string, @Body('status') status: string) {
    return this.ordersService.updateStatus(id, status);
  }
}
