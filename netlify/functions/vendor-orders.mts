import type { Config, Context } from "@netlify/functions";
import { and, eq, isNull } from "drizzle-orm";
import { orders } from "../../db/schema.js";
import { listOrders, updateOrderStatus } from "../lib/orders.mjs";
import { readVendorId } from "../lib/session.mjs";

// Orders for the vendor app. Vendors only see and change orders assigned to them.

const dayInLagos = (date: Date) => date.toLocaleDateString("en-CA", { timeZone: "Africa/Lagos" });

async function getSummary(vendorId: number) {
  const all = await listOrders(eq(orders.vendorId, vendorId));
  const totalRevenue = all.reduce((sum, order) => sum + order.total, 0);
  const today = dayInLagos(new Date());
  return {
    totalOrders: all.length,
    totalRevenue,
    pendingOrders: all.filter((order) => order.status === "new").length,
    completedToday: all.filter(
      (order) => order.status === "delivered" && dayInLagos(order.updatedAt) === today,
    ).length,
    avgOrderValue: all.length ? totalRevenue / all.length : 0,
  };
}

export default async (req: Request, context: Context) => {
  try {
    const vendorId = await readVendorId(req);
    if (!vendorId) return Response.json({ message: "Please sign in again." }, { status: 401 });

    const { pathname } = new URL(req.url);
    if (req.method === "GET" && pathname === "/vendor/summary") {
      return Response.json(await getSummary(vendorId));
    }
    if (req.method === "GET" && pathname === "/vendor/orders") {
      return Response.json(await listOrders(eq(orders.vendorId, vendorId)));
    }
    if (req.method === "PATCH" && context.params.orderId) {
      const own = and(eq(orders.id, context.params.orderId), eq(orders.vendorId, vendorId));
      const [order] = await listOrders(own);
      if (order?.riderId) {
        return Response.json(
          { message: `${order.rider} is delivering this order, so its status can't be changed here.` },
          { status: 409 },
        );
      }
      return await updateOrderStatus(req, and(own, isNull(orders.riderId)));
    }
    return Response.json({ message: "Not found." }, { status: 404 });
  } catch (error) {
    console.error("Vendor request failed", error);
    return Response.json(
      { message: "Something went wrong. Please try again later." },
      { status: 500 },
    );
  }
};

export const config: Config = {
  path: ["/vendor/summary", "/vendor/orders", "/vendor/orders/:orderId/status"],
  method: ["GET", "PATCH"],
};
