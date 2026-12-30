import { createHash } from "node:crypto";
import { eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { customerSessions } from "../../db/schema.js";

export function hashToken(accessToken: string): string {
  return createHash("sha256").update(accessToken).digest("hex");
}

/** Returns the signed-in customer's ID, or undefined without a valid access token. */
export async function readCustomerId(req: Request): Promise<number | undefined> {
  const accessToken = req.headers.get("authorization")?.match(/^Bearer (.+)$/)?.[1];
  if (!accessToken) return undefined;
  const [session] = await db
    .select({ customerId: customerSessions.customerId })
    .from(customerSessions)
    .where(eq(customerSessions.tokenHash, hashToken(accessToken)))
    .limit(1);
  return session?.customerId;
}
