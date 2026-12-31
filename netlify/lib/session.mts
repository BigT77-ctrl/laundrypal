import { createHash } from "node:crypto";
import { and, eq, gt } from "drizzle-orm";
import { db } from "../../db/index.js";
import {
  adminSessions,
  customerSessions,
  riders,
  riderSessions,
  vendors,
  vendorSessions,
} from "../../db/schema.js";

export function hashToken(accessToken: string): string {
  return createHash("sha256").update(accessToken).digest("hex");
}

function readAccessToken(req: Request): string | undefined {
  return req.headers.get("authorization")?.match(/^Bearer (.+)$/)?.[1];
}

/** Whether the request carries the access token of an admin session that hasn't expired. */
export async function isAdmin(req: Request): Promise<boolean> {
  const accessToken = readAccessToken(req);
  if (!accessToken) return false;
  const sessions = await db
    .select({ expiresAt: adminSessions.expiresAt })
    .from(adminSessions)
    .where(
      and(eq(adminSessions.tokenHash, hashToken(accessToken)), gt(adminSessions.expiresAt, new Date())),
    )
    .limit(1);
  return sessions.length > 0;
}

/** Returns the signed-in customer's ID, or undefined without a valid access token. */
export async function readCustomerId(req: Request): Promise<number | undefined> {
  const accessToken = readAccessToken(req);
  if (!accessToken) return undefined;
  const [session] = await db
    .select({ customerId: customerSessions.customerId })
    .from(customerSessions)
    .where(eq(customerSessions.tokenHash, hashToken(accessToken)))
    .limit(1);
  return session?.customerId;
}

/** Returns the signed-in vendor's ID. Blocking a vendor ends their access immediately. */
export async function readVendorId(req: Request): Promise<number | undefined> {
  const accessToken = readAccessToken(req);
  if (!accessToken) return undefined;
  const [session] = await db
    .select({ vendorId: vendorSessions.vendorId })
    .from(vendorSessions)
    .innerJoin(vendors, eq(vendorSessions.vendorId, vendors.id))
    .where(
      and(
        eq(vendorSessions.tokenHash, hashToken(accessToken)),
        gt(vendorSessions.expiresAt, new Date()),
        eq(vendors.status, "approved"),
      ),
    )
    .limit(1);
  return session?.vendorId;
}

/** Returns the signed-in rider. Blocking a rider ends their access immediately. */
export async function readRider(req: Request) {
  const accessToken = readAccessToken(req);
  if (!accessToken) return undefined;
  const [rider] = await db
    .select({ id: riders.id, fullName: riders.fullName, email: riders.email })
    .from(riderSessions)
    .innerJoin(riders, eq(riderSessions.riderId, riders.id))
    .where(
      and(
        eq(riderSessions.tokenHash, hashToken(accessToken)),
        gt(riderSessions.expiresAt, new Date()),
        eq(riders.status, "approved"),
      ),
    )
    .limit(1);
  return rider;
}
