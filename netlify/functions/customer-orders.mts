import type { Config, Context } from "@netlify/functions";
import { and, desc, eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { orders } from "../../db/schema.js";
import { readCustomerId } from "../lib/session.mjs";

// Orders and live tracking for the customer app. Customers only see their own orders.

export default async (req: Request, context: Context) => {
  try {
    const customerId = await readCustomerId(req);
    if (!customerId) {
      return Response.json({ message: "Please sign in again." }, { status: 401 });
    }

    if (new URL(req.url).pathname === "/orders") {
      const customerOrders = await db
        .select({
          id: orders.id,
          service: orders.service,
          status: orders.status,
          address: orders.address,
        })
        .from(orders)
        .where(eq(orders.customerId, customerId))
        .orderBy(desc(orders.createdAt));
      return Response.json(customerOrders);
    }

    const orderId = context.params.orderId ?? "";
    const [location] = await db
      .select({ latitude: orders.riderLatitude, longitude: orders.riderLongitude })
      .from(orders)
      .where(and(eq(orders.id, orderId), eq(orders.customerId, customerId)))
      .limit(1);
    if (location?.latitude == null || location.longitude == null) {
      return Response.json({ message: "No rider location for this order yet." }, { status: 404 });
    }
    return Response.json({ orderId, ...location });
  } catch (error) {
    console.error("Loading customer orders failed", error);
    return Response.json(
      { message: "Something went wrong. Please try again later." },
      { status: 500 },
    );
  }
};

export const config: Config = {
  path: ["/orders", "/tracking/:orderId"],
  method: "GET",
};
