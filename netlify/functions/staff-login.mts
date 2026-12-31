import type { Config } from "@netlify/functions";
import { createHash, randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";
import { eq, lt } from "drizzle-orm";
import { db } from "../../db/index.js";
import {
  adminSessions,
  riders,
  riderSessions,
  vendors,
  vendorSessions,
} from "../../db/schema.js";
import { hashToken } from "../lib/session.mjs";

// Password sign-in for the admin dashboard, the vendor app and the rider app, and
// sign-up for vendors and riders.
// They share one function because they share one rate limit (see config below).

const SESSION_HOURS = 12;
const scryptAsync = promisify(scrypt) as (
  password: string,
  salt: string,
  length: number,
) => Promise<Buffer>;

type Body = Record<string, unknown>;

const reply = (status: number, message: string) => Response.json({ message }, { status });

function readText(body: Body, field: string): string {
  const value = body[field];
  return typeof value === "string" ? value : "";
}

const readEmail = (body: Body) => readText(body, "email").trim().toLowerCase();
const readLine = (body: Body, field: string) => readText(body, field).trim().replace(/\s+/g, " ");

function newSession() {
  const accessToken = randomBytes(32).toString("base64url");
  return {
    row: {
      tokenHash: hashToken(accessToken),
      expiresAt: new Date(Date.now() + SESSION_HOURS * 60 * 60 * 1000),
    },
    response: { accessToken, tokenType: "Bearer", expiresIn: SESSION_HOURS * 60 * 60 },
  };
}

function matches(value: string, expected: string): boolean {
  const digest = (text: string) => createHash("sha256").update(text).digest();
  return timingSafeEqual(digest(value), digest(expected));
}

/** Checks against ADMIN_EMAIL and ADMIN_PASSWORD. */
async function signInAdmin(body: Body): Promise<Response> {
  const adminEmail = process.env.ADMIN_EMAIL?.trim().toLowerCase();
  const adminPassword = process.env.ADMIN_PASSWORD;
  if (!adminEmail || !adminPassword) {
    console.error("Admin sign-in is not configured: ADMIN_EMAIL or ADMIN_PASSWORD is missing.");
    return reply(503, "Admin sign-in is not available right now.");
  }
  const emailMatches = matches(readEmail(body), adminEmail);
  const passwordMatches = matches(readText(body, "password"), adminPassword);
  if (!emailMatches || !passwordMatches) return reply(401, "Wrong email or password.");

  const session = newSession();
  await db.delete(adminSessions).where(lt(adminSessions.expiresAt, new Date()));
  await db.insert(adminSessions).values(session.row);
  return Response.json(session.response);
}

/** Checks the sign-up details vendors and riders share. */
function checkCredentials(email: string, password: string): Response | undefined {
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return reply(400, "Enter a valid email address.");
  }
  if (password.length < 8 || password.length > 200) {
    return reply(400, "Choose a password with at least 8 characters.");
  }
}

async function hashPassword(password: string) {
  const passwordSalt = randomBytes(16).toString("hex");
  const passwordHash = (await scryptAsync(password, passwordSalt, 64)).toString("hex");
  return { passwordSalt, passwordHash };
}

const registered = (created: unknown[]) =>
  created.length === 0
    ? reply(409, "An account already exists for this email. Please sign in instead.")
    : reply(201, "Account created. You can sign in once LaundryPal has approved it.");

async function registerVendor(body: Body): Promise<Response> {
  const businessName = readLine(body, "businessName");
  const address = readLine(body, "address");
  const email = readEmail(body);
  const password = readText(body, "password");
  if (businessName.length < 2 || businessName.length > 80) {
    return reply(400, "Enter your business name (2 to 80 characters).");
  }
  if (address.length < 5 || address.length > 200) {
    return reply(400, "Enter the address where riders collect orders.");
  }
  const problem = checkCredentials(email, password);
  if (problem) return problem;
  return registered(
    await db
      .insert(vendors)
      .values({ businessName, address, email, ...(await hashPassword(password)) })
      .onConflictDoNothing()
      .returning({ id: vendors.id }),
  );
}

async function registerRider(body: Body): Promise<Response> {
  const fullName = readLine(body, "fullName");
  const email = readEmail(body);
  const password = readText(body, "password");
  if (fullName.length < 2 || fullName.length > 80) {
    return reply(400, "Enter your full name (2 to 80 characters).");
  }
  const problem = checkCredentials(email, password);
  if (problem) return problem;
  return registered(
    await db
      .insert(riders)
      .values({ fullName, email, ...(await hashPassword(password)) })
      .onConflictDoNothing()
      .returning({ id: riders.id }),
  );
}

type Account = { passwordSalt: string; passwordHash: string; status: string };

/** Returns the reply that refuses the sign-in, or undefined when it may go ahead. */
async function refuseSignIn(account: Account | undefined, body: Body): Promise<Response | undefined> {
  // Hash even for unknown emails, so response times don't reveal which accounts exist.
  const hash = await scryptAsync(readText(body, "password"), account?.passwordSalt ?? "none", 64);
  if (!account || !timingSafeEqual(hash, Buffer.from(account.passwordHash, "hex"))) {
    return reply(401, "Wrong email or password.");
  }
  if (account.status === "pending") {
    return reply(403, "Your account is waiting for approval. Please try again later.");
  }
  if (account.status !== "approved") {
    return reply(403, "This account is blocked. Please contact LaundryPal.");
  }
}

async function signInVendor(body: Body): Promise<Response> {
  const [vendor] = await db.select().from(vendors).where(eq(vendors.email, readEmail(body))).limit(1);
  const refusal = await refuseSignIn(vendor, body);
  if (refusal) return refusal;

  const session = newSession();
  await db.delete(vendorSessions).where(lt(vendorSessions.expiresAt, new Date()));
  await db.insert(vendorSessions).values({ ...session.row, vendorId: vendor.id });
  return Response.json(session.response);
}

async function signInRider(body: Body): Promise<Response> {
  const [rider] = await db.select().from(riders).where(eq(riders.email, readEmail(body))).limit(1);
  const refusal = await refuseSignIn(rider, body);
  if (refusal) return refusal;

  const session = newSession();
  await db.delete(riderSessions).where(lt(riderSessions.expiresAt, new Date()));
  await db.insert(riderSessions).values({ ...session.row, riderId: rider.id });
  return Response.json(session.response);
}

export default async (req: Request) => {
  try {
    const json: unknown = await req.json().catch(() => null);
    const body = (json && typeof json === "object" ? json : {}) as Body;
    switch (new URL(req.url).pathname) {
      case "/auth/admin/login":
        return await signInAdmin(body);
      case "/auth/vendor/register":
        return await registerVendor(body);
      case "/auth/vendor/login":
        return await signInVendor(body);
      case "/auth/rider/register":
        return await registerRider(body);
      case "/auth/rider/login":
        return await signInRider(body);
      default:
        return reply(404, "Not found.");
    }
  } catch (error) {
    console.error("Staff sign-in failed", error);
    return reply(500, "Something went wrong. Please try again later.");
  }
};

export const config: Config = {
  path: [
    "/auth/admin/login",
    "/auth/vendor/register",
    "/auth/vendor/login",
    "/auth/rider/register",
    "/auth/rider/login",
  ],
  method: "POST",
  // Slows down password guessing and bulk sign-ups. The plan allows two rate
  // limit rules per project; customer-auth uses the other one.
  rateLimit: { windowLimit: 5, windowSize: 60, aggregateBy: ["ip", "domain"] },
};
