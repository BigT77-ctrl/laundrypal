import type { Config, Context } from "@netlify/functions";
import { and, asc, eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { orders, vendors } from "../../db/schema.js";
import { listOrders, updateOrderStatus } from "../lib/orders.mjs";
import { isAdmin } from "../lib/session.mjs";

// Orders and vendor accounts for the admin dashboard. Every request needs an admin session.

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

async function getSummary() {
  const [all, allVendors] = await Promise.all([listOrders(), listVendors()]);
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
  };
}

/** Approves or blocks a vendor account. */
async function updateVendor(req: Request, vendorId: string): Promise<Response> {
  const body = (await req.json().catch(() => null)) as { status?: unknown } | null;
  const status = body?.status;
  if (status !== "approved" && status !== "blocked") {
    return Response.json({ message: "status must be approved or blocked." }, { status: 400 });
  }
  const [vendor] = /^\d{1,9}$/.test(vendorId)
    ? await db
        .update(vendors)
        .set({ status })
        .where(eq(vendors.id, Number(vendorId)))
        .returning({ id: vendors.id, status: vendors.status })
    : [];
  if (!vendor) return Response.json({ message: "Vendor not found." }, { status: 404 });
  return Response.json(vendor);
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

export default async (req: Request, context: Context) => {
  try {
    if (!(await isAdmin(req))) {
      return Response.json({ message: "Please sign in again." }, { status: 401 });
    }
    const { pathname } = new URL(req.url);
    const { orderId, vendorId } = context.params;
    if (req.method === "GET" && pathname === "/admin/summary") {
      return Response.json(await getSummary());
    }
    if (req.method === "GET" && pathname === "/admin/orders") {
      return Response.json(await listOrders());
    }
    if (req.method === "PATCH" && vendorId) return await updateVendor(req, vendorId);
    if (req.method === "PATCH" && orderId) {
      return pathname.endsWith("/vendor")
        ? await assignVendor(req, orderId)
        : await updateOrderStatus(req, eq(orders.id, orderId));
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
    "/admin/vendors/:vendorId/status",
  ],
  method: ["GET", "PATCH"],
};
