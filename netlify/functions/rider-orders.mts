import type { Config, Context } from "@netlify/functions";
import { and, desc, eq, isNotNull, isNull, or } from "drizzle-orm";
import { db } from "../../db/index.js";
import { customers, orders, vendors } from "../../db/schema.js";
import { readRiderFee } from "../lib/orders.mjs";
import { readRider } from "../lib/session.mjs";

// Deliveries for the rider app. A rider sees orders waiting for a rider, plus their own.

const reply = (status: number, message: string) => Response.json({ message }, { status });

// Orders any rider can accept. Without a laundry there is nowhere to collect them.
const available = and(
  eq(orders.status, "ready"),
  isNull(orders.riderId),
  isNotNull(orders.vendorId),
);

const dayInLagos = (date: Date) => date.toLocaleDateString("en-CA", { timeZone: "Africa/Lagos" });

/** The Monday of the current week in Lagos, as YYYY-MM-DD. */
function weekStart(today: string): string {
  const date = new Date(`${today}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() - ((date.getUTCDay() + 6) % 7));
  return date.toISOString().slice(0, 10);
}

async function getTasks(rider: { id: number; fullName: string }) {
  const [rows, fee] = await Promise.all([
    db
      .select({
        id: orders.id,
        riderId: orders.riderId,
        customer: customers.fullName,
        customerPhone: customers.phoneNumber,
        address: orders.address,
        laundry: vendors.businessName,
        laundryAddress: vendors.address,
        service: orders.service,
        status: orders.status,
        fee: orders.riderFee,
        deliveredAt: orders.deliveredAt,
      })
      .from(orders)
      .innerJoin(customers, eq(orders.customerId, customers.id))
      .leftJoin(vendors, eq(orders.vendorId, vendors.id))
      .where(or(eq(orders.riderId, rider.id), available))
      .orderBy(desc(orders.updatedAt)),
    readRiderFee(),
  ]);

  const mine = rows.filter((order) => order.riderId === rider.id);
  const delivered = mine
    .filter((order) => order.status === "delivered")
    .sort((a, b) => Number(b.deliveredAt) - Number(a.deliveredAt));
  const today = dayInLagos(new Date());
  const monday = weekStart(today);
  const earnedSince = (day: string) =>
    delivered
      .filter((order) => order.deliveredAt && dayInLagos(order.deliveredAt) >= day)
      .reduce((sum, order) => sum + (order.fee ?? 0), 0);

  return {
    rider: rider.fullName,
    fee,
    // Customer names and phone numbers are only for the rider who accepted the order.
    available: rows
      .filter((order) => order.riderId === null)
      .map((order) => ({ ...order, customer: null, customerPhone: null, fee })),
    active: mine.filter((order) => order.status !== "delivered"),
    delivered: delivered.slice(0, 50).map((order) => ({ ...order, customerPhone: null })),
    earnedToday: earnedSince(today),
    earnedThisWeek: earnedSince(monday),
  };
}

async function accept(riderId: number, orderId: string): Promise<Response> {
  const riderFee = await readRiderFee();
  // One conditional update, so two riders accepting together can't both get the order.
  const [order] = await db
    .update(orders)
    .set({ riderId, riderFee, updatedAt: new Date() })
    .where(and(eq(orders.id, orderId), available))
    .returning({ id: orders.id });
  return order
    ? Response.json(order)
    : reply(409, "This delivery is no longer available. Another rider may have taken it.");
}

/** Puts an order the rider hasn't collected yet back on the shared list. */
async function giveBack(riderId: number, orderId: string): Promise<Response> {
  const [order] = await db
    .update(orders)
    .set({ riderId: null, riderFee: null, updatedAt: new Date() })
    .where(and(eq(orders.id, orderId), eq(orders.riderId, riderId), eq(orders.status, "ready")))
    .returning({ id: orders.id });
  return order ? Response.json(order) : reply(409, "Only orders you haven't collected can be given back.");
}

async function advance(req: Request, riderId: number, orderId: string): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { status?: unknown } | null;
  const status = body?.status;
  if (status !== "picked_up" && status !== "delivered") {
    return reply(400, "status must be picked_up or delivered.");
  }
  const now = new Date();
  const [order] = await db
    .update(orders)
    .set({
      status,
      updatedAt: now,
      deliveredAt: status === "delivered" ? now : null,
      riderLatitude: null,
      riderLongitude: null,
    })
    .where(
      and(
        eq(orders.id, orderId),
        eq(orders.riderId, riderId),
        eq(orders.status, status === "picked_up" ? "ready" : "picked_up"),
      ),
    )
    .returning({ id: orders.id });
  return order ? Response.json(order) : reply(409, "This order has changed. Refresh your tasks and try again.");
}

/** Shares the rider's position with the customers whose orders they are carrying. */
async function updateLocation(req: Request, riderId: number): Promise<Response> {
  const body = (await req.json().catch(() => null)) as {
    latitude?: unknown;
    longitude?: unknown;
  } | null;
  const inRange = (value: unknown, limit: number): value is number =>
    typeof value === "number" && Math.abs(value) <= limit;
  if (!inRange(body?.latitude, 90) || !inRange(body?.longitude, 180)) {
    return reply(400, "latitude and longitude must be valid coordinates.");
  }
  const shared = await db
    .update(orders)
    .set({ riderLatitude: body.latitude, riderLongitude: body.longitude })
    .where(and(eq(orders.riderId, riderId), eq(orders.status, "picked_up")))
    .returning({ id: orders.id });
  return Response.json({ orders: shared.length });
}

export default async (req: Request, context: Context) => {
  try {
    const rider = await readRider(req);
    if (!rider) return reply(401, "Please sign in again.");

    const { pathname } = new URL(req.url);
    const { orderId } = context.params;
    if (req.method === "GET" && pathname === "/rider/tasks") {
      return Response.json(await getTasks(rider));
    }
    if (req.method === "PUT" && pathname === "/rider/location") {
      return await updateLocation(req, rider.id);
    }
    if (req.method === "POST" && orderId) {
      if (pathname.endsWith("/accept")) return await accept(rider.id, orderId);
      if (pathname.endsWith("/give-back")) return await giveBack(rider.id, orderId);
    }
    if (req.method === "PATCH" && orderId) return await advance(req, rider.id, orderId);
    return reply(404, "Not found.");
  } catch (error) {
    console.error("Rider request failed", error);
    return reply(500, "Something went wrong. Please try again later.");
  }
};

export const config: Config = {
  path: [
    "/rider/tasks",
    "/rider/location",
    "/rider/orders/:orderId/accept",
    "/rider/orders/:orderId/give-back",
    "/rider/orders/:orderId/status",
  ],
  method: ["GET", "POST", "PATCH", "PUT"],
};
