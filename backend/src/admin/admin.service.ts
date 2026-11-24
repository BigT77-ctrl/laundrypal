import { Injectable } from '@nestjs/common';

interface AdminSummary {
  totalOrders: number;
  totalRevenue: number;
  pendingOrders: number;
  completedToday: number;
  avgOrderValue: number;
}

interface AdminStats {
  timestamp: Date;
  metric: string;
  value: number;
}

@Injectable()
export class AdminService {
  private mockStats: AdminStats[] = [];

  constructor() {
    this.initializeMockData();
  }

  private initializeMockData() {
    this.mockStats = [
      { timestamp: new Date(), metric: 'orders_created', value: 150 },
      { timestamp: new Date(), metric: 'revenue', value: 15000 },
      { timestamp: new Date(), metric: 'active_users', value: 320 },
    ];
  }

  getSummary(): AdminSummary {
    return {
      totalOrders: 1250,
      totalRevenue: 125000,
      pendingOrders: 45,
      completedToday: 87,
      avgOrderValue: 100,
    };
  }

  getSystemHealth() {
    return {
      status: 'healthy',
      timestamp: new Date(),
      uptime: process.uptime(),
      memory: process.memoryUsage(),
      version: '1.0.0',
    };
  }

  getRecentActivity(limit = 10) {
    return {
      activities: [
        {
          id: 1,
          type: 'order_created',
          description: 'New order created',
          timestamp: new Date(),
          userId: 'user_123',
        },
        {
          id: 2,
          type: 'order_completed',
          description: 'Order completed',
          timestamp: new Date(Date.now() - 3600000),
          userId: 'user_456',
        },
      ],
      count: 2,
      limit,
    };
  }

  getDashboardMetrics() {
    return {
      daily: {
        orders: 87,
        revenue: 8700,
        newUsers: 23,
      },
      weekly: {
        orders: 580,
        revenue: 58000,
        newUsers: 145,
      },
      monthly: {
        orders: 2300,
        revenue: 230000,
        newUsers: 580,
      },
    };
  }

  logAdminAction(action: string, details: Record<string, any>) {
    console.log(`[ADMIN ACTION] ${action}:`, details);
    return {
      success: true,
      timestamp: new Date(),
      action,
    };
  }
}
