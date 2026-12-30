import type { Config, Context } from "@netlify/functions";
import { desc, eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { customers, orders } from "../../db/schema.js";
import { isAdmin } from "../lib/session.mjs";

// Order data for the admin dashboard. Every request needs an admin session.

const STATUSES = ["new", "confirmed", "washing", "ready", "picked_up", "delivered"];

async function listOrders() {
  const rows = await db
    .select({
      id: orders.id,
      customer: customers.fullName,
      service: orders.service,
      status: orders.status,
      address: orders.address,
      total: orders.total,
      pickupWindow: orders.pickupWindow,
      updatedAt: orders.updatedAt,
    })
    .from(orders)
    .innerJoin(customers, eq(orders.customerId, customers.id))
    .orderBy(desc(orders.createdAt));
  return rows.map((order) => ({
    ...order,
    pickupWindow: order.pickupWindow ?? "Pickup not scheduled",
  }));
}

async function getSummary() {
  const all = await listOrders();
  const withStatus = (status: string) => all.filter((order) => order.status === status);
  const active = all.filter((order) => order.status !== "delivered");
  return {
    totalOrders: all.length,
    activeOrders: active.length,
    readyForPickup: withStatus("ready").length,
    deliveredOrders: withStatus("delivered").length,
    revenue: all.reduce((sum, order) => sum + order.total, 0),
    orders: active,
  };
}

async function updateStatus(req: Request, orderId: string): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { status?: unknown } | null;
  const status = body?.status;
  if (typeof status !== "string" || !STATUSES.includes(status)) {
    return Response.json({ message: `status must be one of: ${STATUSES.join(", ")}.` }, { status: 400 });
  }
  const [order] = await db
    .update(orders)
    .set({ status, updatedAt: new Date() })
    .where(eq(orders.id, orderId))
    .returning();
  if (!order) return Response.json({ message: `Order ${orderId} was not found.` }, { status: 404 });
  return Response.json(order);
}

export default async (req: Request, context: Context) => {
  try {
    if (!(await isAdmin(req))) {
      return Response.json({ message: "Please sign in again." }, { status: 401 });
    }
    const { pathname } = new URL(req.url);
    if (req.method === "GET" && pathname === "/admin/summary") {
      return Response.json(await getSummary());
    }
    if (req.method === "GET" && pathname === "/admin/orders") {
      return Response.json(await listOrders());
    }
    if (req.method === "PATCH" && context.params.orderId) {
      return await updateStatus(req, context.params.orderId);
    }
    return Response.json({ message: "Not found." }, { status: 404 });
  } catch (error) {
    console.error("Admin request failed", error);
    return Response.json(
      { message: "Something went wrong. Please try again later." },
      { status: 500 },
    );
  }
};

export const config: Config = {
  path: ["/admin/summary", "/admin/orders", "/admin/orders/:orderId/status"],
  method: ["GET", "PATCH"],
};
