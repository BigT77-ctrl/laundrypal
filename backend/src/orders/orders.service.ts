import { Injectable, NotFoundException } from '@nestjs/common';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import {
  LaundryData,
  LaundryOrder,
  OrderStatus,
  RiderLocation,
} from './orders.types';

const validStatuses = new Set<OrderStatus>([
  'new',
  'confirmed',
  'washing',
  'ready',
  'picked_up',
  'delivered',
]);

@Injectable()
export class OrdersService {
  private readonly dataPath = join(
    process.cwd(),
    '..',
    'database',
    'laundrypal.json',
  );
  private data: LaundryData | undefined;

  async listOrders(role?: string, customer?: string): Promise<LaundryOrder[]> {
    const data = await this.load();
    if (role === 'customer') {
      const customerName = customer?.trim() || 'Olivia Martin';
      return data.orders.filter((order) => order.customer === customerName);
    }
    if (role === 'vendor')
      return data.orders.filter((order) => order.vendor === 'Fresh & Fold Co.');
    if (role === 'rider') {
      return data.orders.filter(
        (order) =>
          order.rider === 'Jordan Davis' &&
          ['ready', 'picked_up', 'delivered'].includes(order.status),
      );
    }
    return data.orders;
  }

  async updateStatus(id: string, status: string): Promise<LaundryOrder> {
    if (!validStatuses.has(status as OrderStatus)) {
      throw new NotFoundException(`Unsupported order status: ${status}`);
    }
    const data = await this.load();
    const order = data.orders.find((candidate) => candidate.id === id);
    if (!order) throw new NotFoundException(`Order ${id} was not found.`);

    order.status = status as OrderStatus;
    order.updatedAt = new Date().toISOString();
    await this.save(data);
    return order;
  }

  async getLocation(orderId: string): Promise<RiderLocation> {
    const data = await this.load();
    const location = data.locations.find(
      (candidate) => candidate.orderId === orderId,
    );
    if (!location)
      throw new NotFoundException(`No rider location exists for ${orderId}.`);
    return location;
  }

  async updateLocation(
    orderId: string,
    latitude: unknown,
    longitude: unknown,
  ): Promise<RiderLocation> {
    if (typeof latitude !== 'number' || typeof longitude !== 'number') {
      throw new NotFoundException('latitude and longitude must be numbers.');
    }
    const data = await this.load();
    const location = data.locations.find(
      (candidate) => candidate.orderId === orderId,
    );
    if (!location)
      throw new NotFoundException(`No rider location exists for ${orderId}.`);

    location.latitude = latitude;
    location.longitude = longitude;
    location.updatedAt = new Date().toISOString();
    await this.save(data);
    return location;
  }

  async getSummary() {
    const orders = await this.listOrders();
    const activeOrders = orders.filter((order) => order.status !== 'delivered');
    const revenue = orders.reduce((total, order) => total + order.total, 0);
    const today = new Date().toISOString().slice(0, 10);
    return {
      totalOrders: orders.length,
      activeOrders: activeOrders.length,
      readyForPickup: orders.filter((order) => order.status === 'ready').length,
      deliveredOrders: orders.filter((order) => order.status === 'delivered')
        .length,
      revenue,
      totalRevenue: revenue,
      pendingOrders: orders.filter((order) => order.status === 'new').length,
      completedToday: orders.filter(
        (order) =>
          order.status === 'delivered' && order.updatedAt.startsWith(today),
      ).length,
      avgOrderValue: orders.length ? revenue / orders.length : 0,
      orders: activeOrders,
    };
  }

  private async load(): Promise<LaundryData> {
    if (this.data) return this.data;
    try {
      this.data = JSON.parse(
        await readFile(this.dataPath, 'utf8'),
      ) as LaundryData;
    } catch (error: unknown) {
      if ((error as NodeJS.ErrnoException).code !== 'ENOENT') {
        throw error;
      }
      this.data = this.seedData();
      await this.save(this.data);
    }
    return this.data;
  }

  private async save(data: LaundryData): Promise<void> {
    await mkdir(join(process.cwd(), '..', 'database'), { recursive: true });
    await writeFile(
      this.dataPath,
      `${JSON.stringify(data, null, 2)}\n`,
      'utf8',
    );
  }

  private seedData(): LaundryData {
    const updatedAt = new Date().toISOString();
    return {
      orders: [
        {
          id: 'LP-2048',
          customer: 'Olivia Martin',
          vendor: 'Fresh & Fold Co.',
          rider: 'Jordan Davis',
          service: 'Wash & Fold',
          items: '8 items · 4.2 kg',
          total: 24.5,
          pickupWindow: 'Today, 2:00–3:00 PM',
          address: '148 Willow Street',
          status: 'picked_up',
          updatedAt,
        },
        {
          id: 'LP-2047',
          customer: 'Ethan Wilson',
          vendor: 'Fresh & Fold Co.',
          rider: 'Jordan Davis',
          service: 'Wash & Iron',
          items: '5 items · 2.8 kg',
          total: 32,
          pickupWindow: 'Today, 1:00–2:00 PM',
          address: '72 Garden Avenue',
          status: 'confirmed',
          updatedAt,
        },
        {
          id: 'LP-2046',
          customer: 'Sophia Chen',
          vendor: 'Fresh & Fold Co.',
          rider: 'Jordan Davis',
          service: 'Dry Cleaning',
          items: '3 garments',
          total: 42,
          pickupWindow: 'Today, 4:00–5:00 PM',
          address: '21 Park Lane',
          status: 'washing',
          updatedAt,
        },
        {
          id: 'LP-2045',
          customer: 'Noah Williams',
          vendor: 'Fresh & Fold Co.',
          rider: 'Jordan Davis',
          service: 'Wash & Fold',
          items: '6 items · 3.1 kg',
          total: 18.75,
          pickupWindow: 'Today, 12:00–1:00 PM',
          address: '72 Garden Avenue',
          status: 'ready',
          updatedAt,
        },
        {
          id: 'LP-2044',
          customer: 'Ava Johnson',
          vendor: 'Fresh & Fold Co.',
          rider: 'Jordan Davis',
          service: 'Wash & Fold',
          items: '10 items · 5.6 kg',
          total: 29,
          pickupWindow: 'Picked up yesterday',
          address: '21 Park Lane',
          status: 'delivered',
          updatedAt,
        },
      ],
      locations: [
        {
          orderId: 'LP-2048',
          latitude: 40.7206,
          longitude: -74.0084,
          updatedAt,
        },
      ],
    };
  }
}
