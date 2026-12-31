import { desc, eq, type SQL } from "drizzle-orm";
import { db } from "../../db/index.js";
import { customers, orders, riders, settings, vendors } from "../../db/schema.js";

export const ORDER_STATUSES = ["new", "confirmed", "washing", "ready", "picked_up", "delivered"];

/** The statuses in which an order can have a rider. */
const RIDER_STATUSES = ["ready", "picked_up", "delivered"];

/** What a rider earns for each delivery, or null until an admin sets it. */
export async function readRiderFee(): Promise<number | null> {
  const [row] = await db.select({ riderFee: settings.riderFee }).from(settings).limit(1);
  return row?.riderFee ?? null;
}

/** Orders, newest first, in the shape the admin and vendor apps display. */
export async function listOrders(filter?: SQL) {
  const rows = await db
    .select({
      id: orders.id,
      customer: customers.fullName,
      vendorId: orders.vendorId,
      vendor: vendors.businessName,
      riderId: orders.riderId,
      rider: riders.fullName,
      service: orders.service,
      status: orders.status,
      address: orders.address,
      total: orders.total,
      pickupWindow: orders.pickupWindow,
      createdAt: orders.createdAt,
      updatedAt: orders.updatedAt,
    })
    .from(orders)
    .innerJoin(customers, eq(orders.customerId, customers.id))
    .leftJoin(vendors, eq(orders.vendorId, vendors.id))
    .leftJoin(riders, eq(orders.riderId, riders.id))
    .where(filter)
    .orderBy(desc(orders.createdAt));
  return rows.map((order) => ({
    ...order,
    pickupWindow: order.pickupWindow ?? "Pickup not scheduled",
  }));
}

/** Changes the status of the order matching the filter and returns the response to send. */
export async function updateOrderStatus(req: Request, filter: SQL | undefined): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { status?: unknown } | null;
  const status = body?.status;
  if (typeof status !== "string" || !ORDER_STATUSES.includes(status)) {
    return Response.json(
      { message: `status must be one of: ${ORDER_STATUSES.join(", ")}.` },
      { status: 400 },
    );
  }
  const [updated] = await db
    .update(orders)
    .set({
      status,
      updatedAt: new Date(),
      deliveredAt: status === "delivered" ? new Date() : null,
      // An order sent back to the laundry no longer has a rider.
      ...(!RIDER_STATUSES.includes(status) && { riderId: null, riderFee: null }),
      ...(status !== "picked_up" && { riderLatitude: null, riderLongitude: null }),
    })
    .where(filter)
    .returning({ id: orders.id });
  if (!updated) return Response.json({ message: "Order not found." }, { status: 404 });
  const [order] = await listOrders(eq(orders.id, updated.id));
  return Response.json(order);
}
