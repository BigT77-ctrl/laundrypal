import { Body, Controller, Get, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { OrdersService } from '../orders/orders.service';
import { AdminJwtGuard } from './admin-jwt.guard';
import { AdminService } from './admin.service';

@Controller('admin')
@UseGuards(AdminJwtGuard)
export class AdminController {
  constructor(
    private readonly ordersService: OrdersService,
    private readonly adminService: AdminService,
  ) {}

  @Get('health')
  health() {
    return this.adminService.getSystemHealth();
  }

  @Get('summary')
  getSummary(): Record<string, any> {
    return this.adminService.getSummary();
  }

  @Get('metrics')
  getMetrics() {
    return this.adminService.getDashboardMetrics();
  }

  @Get('activity')
  getActivity() {
    return this.adminService.getRecentActivity();
  }

  @Get('orders')
  listOrders() {
    return this.ordersService.listOrders();
  }

  @Patch('orders/:id/status')
  updateOrderStatus(@Param('id') id: string, @Body('status') status: string) {
    this.adminService.logAdminAction('order_status_updated', { orderId: id, newStatus: status });
    return this.ordersService.updateStatus(id, status);
  }

  @Post('actions/:action')
  executeAction(@Param('action') action: string, @Body() payload: Record<string, any>) {
    return this.adminService.logAdminAction(action, payload);
  }
}
