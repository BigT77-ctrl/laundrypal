export type OrderStatus =
  | 'new'
  | 'confirmed'
  | 'washing'
  | 'ready'
  | 'picked_up'
  | 'delivered';

export interface LaundryOrder {
  id: string;
  customer: string;
  vendor: string;
  rider: string;
  service: string;
  items: string;
  total: number;
  pickupWindow: string;
  address: string;
  status: OrderStatus;
  updatedAt: string;
}

export interface RiderLocation {
  orderId: string;
  latitude: number;
  longitude: number;
  updatedAt: string;
}

export interface LaundryData {
  orders: LaundryOrder[];
  locations: RiderLocation[];
}
