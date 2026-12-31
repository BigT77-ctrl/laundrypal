import type { Config, Context } from "@netlify/functions";
import { and, asc, eq, inArray, isNotNull, isNull, sql } from "drizzle-orm";
import { db } from "../../db/index.js";
import { orders, riders, settings, vendors } from "../../db/schema.js";
import { listOrders, readRiderFee, updateOrderStatus } from "../lib/orders.mjs";
import { isAdmin } from "../lib/session.mjs";

// Orders, vendor and rider accounts, and settings for the admin dashboard. Every request needs an admin session.

const listVendors = () =>
  db
    .select({
      id: vendors.id,
      businessName: vendors.businessName,
      email: vendors.email,
      status: vendors.status,
    })
    .from(vendors)
    .orderBy(asc(vendors.businessName));

const listRiders = () =>
  db
    .select({
      id: riders.id,
      fullName: riders.fullName,
      email: riders.email,
      status: riders.status,
      deliveries: sql<number>`count(${orders.id})::int`,
      earned: sql<number>`coalesce(sum(${orders.riderFee}), 0)::float`,
    })
    .from(riders)
    .leftJoin(orders, and(eq(orders.riderId, riders.id), eq(orders.status, "delivered")))
    .groupBy(riders.id)
    .orderBy(asc(riders.fullName));

async function getSummary() {
  const [all, allVendors, allRiders, riderFee] = await Promise.all([
    listOrders(),
    listVendors(),
    listRiders(),
    readRiderFee(),
  ]);
  const withStatus = (status: string) => all.filter((order) => order.status === status);
  const active = all.filter((order) => order.status !== "delivered");
  return {
    totalOrders: all.length,
    activeOrders: active.length,
    readyForPickup: withStatus("ready").length,
    deliveredOrders: withStatus("delivered").length,
    revenue: all.reduce((sum, order) => sum + order.total, 0),
    orders: active,
    vendors: allVendors,
    riders: allRiders,
    riderFee,
  };
}

/** Approves or blocks a vendor or rider account. */
async function updateAccount(
  req: Request,
  table: typeof vendors | typeof riders,
  accountId: string,
): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { status?: unknown } | null;
  const status = body?.status;
  if (status !== "approved" && status !== "blocked") {
    return Response.json({ message: "status must be approved or blocked." }, { status: 400 });
  }
  const [account] = /^\d{1,9}$/.test(accountId)
    ? await db
        .update(table)
        .set({ status })
        .where(eq(table.id, Number(accountId)))
        .returning({ id: table.id, status: table.status })
    : [];
  if (!account) return Response.json({ message: "Account not found." }, { status: 404 });
  if (table === riders && status === "blocked") {
    // Orders the rider hasn't collected go back to the other riders.
    await db
      .update(orders)
      .set({ riderId: null, riderFee: null, updatedAt: new Date() })
      .where(and(eq(orders.riderId, account.id), eq(orders.status, "ready")));
  }
  return Response.json(account);
}

/** Hands an order to an approved vendor, or takes it back with a null vendorId. */
async function assignVendor(req: Request, orderId: string): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { vendorId?: unknown } | null;
  const vendorId = body?.vendorId;
  if (vendorId !== null && !Number.isInteger(vendorId)) {
    return Response.json({ message: "vendorId must be a number or null." }, { status: 400 });
  }
  if (vendorId !== null) {
    const approved = await db
      .select({ id: vendors.id })
      .from(vendors)
      .where(and(eq(vendors.id, vendorId as number), eq(vendors.status, "approved")));
    if (approved.length === 0) {
      return Response.json({ message: "Choose an approved vendor." }, { status: 400 });
    }
  }
  const [order] = await db
    .update(orders)
    .set({ vendorId: vendorId as number | null, updatedAt: new Date() })
    .where(eq(orders.id, orderId))
    .returning({ id: orders.id, vendorId: orders.vendorId });
  if (!order) return Response.json({ message: "Order not found." }, { status: 404 });
  return Response.json(order);
}

/** Gives an order that is ready or on its way to another rider, or back to all riders with null. */
async function assignRider(req: Request, orderId: string): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { riderId?: unknown } | null;
  const riderId = body?.riderId;
  if (riderId !== null && !Number.isInteger(riderId)) {
    return Response.json({ message: "riderId must be a number or null." }, { status: 400 });
  }
  if (riderId !== null) {
    const approved = await db
      .select({ id: riders.id })
      .from(riders)
      .where(and(eq(riders.id, riderId as number), eq(riders.status, "approved")));
    if (approved.length === 0) {
      return Response.json({ message: "Choose an approved rider." }, { status: 400 });
    }
  }
  const [order] = await db
    .update(orders)
    .set({
      riderId: riderId as number | null,
      riderFee: riderId === null ? null : await readRiderFee(),
      riderLatitude: null,
      riderLongitude: null,
      updatedAt: new Date(),
    })
    .where(
      and(
        eq(orders.id, orderId),
        // Someone has to be carrying an order that has left the laundry.
        inArray(orders.status, riderId === null ? ["ready"] : ["ready", "picked_up"]),
      ),
    )
    .returning({ id: orders.id, riderId: orders.riderId });
  if (!order) {
    return Response.json(
      { message: "The rider can't be changed at this stage of the order." },
      { status: 409 },
    );
  }
  return Response.json(order);
}

/** Sets what riders earn per delivery. Orders accepted before a fee existed get it too. */
async function updateSettings(req: Request): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { riderFee?: unknown } | null;
  const value = body?.riderFee;
  if (typeof value !== "number" || !(value >= 0 && value <= 1_000_000)) {
    return Response.json(
      { message: "Enter a delivery fee between 0 and 1,000,000 naira." },
      { status: 400 },
    );
  }
  const riderFee = Math.round(value * 100) / 100;
  await db
    .insert(settings)
    .values({ id: 1, riderFee })
    .onConflictDoUpdate({ target: settings.id, set: { riderFee } });
  await db
    .update(orders)
    .set({ riderFee })
    .where(and(isNotNull(orders.riderId), isNull(orders.riderFee)));
  return Response.json({ riderFee });
}

export default async (req: Request, context: Context) => {
  try {
    if (!(await isAdmin(req))) {
      return Response.json({ message: "Please sign in again." }, { status: 401 });
    }
    const { pathname } = new URL(req.url);
    const { orderId, vendorId, riderId } = context.params;
    if (req.method === "GET" && pathname === "/admin/summary") {
      return Response.json(await getSummary());
    }
    if (req.method === "GET" && pathname === "/admin/orders") {
      return Response.json(await listOrders());
    }
    if (req.method === "PATCH" && pathname === "/admin/settings") return await updateSettings(req);
    if (req.method === "PATCH" && vendorId) return await updateAccount(req, vendors, vendorId);
    if (req.method === "PATCH" && riderId) return await updateAccount(req, riders, riderId);
    if (req.method === "PATCH" && orderId) {
      if (pathname.endsWith("/vendor")) return await assignVendor(req, orderId);
      if (pathname.endsWith("/rider")) return await assignRider(req, orderId);
      return await updateOrderStatus(req, eq(orders.id, orderId));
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
  path: [
    "/admin/summary",
    "/admin/orders",
    "/admin/orders/:orderId/status",
    "/admin/orders/:orderId/vendor",
    "/admin/orders/:orderId/rider",
    "/admin/vendors/:vendorId/status",
    "/admin/riders/:riderId/status",
    "/admin/settings",
  ],
  method: ["GET", "PATCH"],
};
