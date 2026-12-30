import type { Config } from "@netlify/functions";
import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import { lt } from "drizzle-orm";
import { db } from "../../db/index.js";
import { adminSessions } from "../../db/schema.js";
import { hashToken } from "../lib/session.mjs";

// Sign-in for the admin dashboard, checked against ADMIN_EMAIL and ADMIN_PASSWORD.

const SESSION_HOURS = 12;

function matches(value: unknown, expected: string): boolean {
  const digest = (text: string) => createHash("sha256").update(text).digest();
  return typeof value === "string" && timingSafeEqual(digest(value), digest(expected));
}

export default async (req: Request) => {
  const adminEmail = process.env.ADMIN_EMAIL?.trim().toLowerCase();
  const adminPassword = process.env.ADMIN_PASSWORD;
  if (!adminEmail || !adminPassword) {
    console.error("Admin sign-in is not configured: ADMIN_EMAIL or ADMIN_PASSWORD is missing.");
    return Response.json({ message: "Admin sign-in is not available right now." }, { status: 503 });
  }

  const body = (await req.json().catch(() => null)) as Record<string, unknown> | null;
  const email = typeof body?.email === "string" ? body.email.trim().toLowerCase() : "";
  const emailMatches = matches(email, adminEmail);
  const passwordMatches = matches(body?.password, adminPassword);
  if (!emailMatches || !passwordMatches) {
    return Response.json({ message: "Wrong email or password." }, { status: 401 });
  }

  try {
    const accessToken = randomBytes(32).toString("base64url");
    await db.delete(adminSessions).where(lt(adminSessions.expiresAt, new Date()));
    await db.insert(adminSessions).values({
      tokenHash: hashToken(accessToken),
      expiresAt: new Date(Date.now() + SESSION_HOURS * 60 * 60 * 1000),
    });
    return Response.json({ accessToken, tokenType: "Bearer", expiresIn: SESSION_HOURS * 60 * 60 });
  } catch (error) {
    console.error("Admin sign-in failed", error);
    return Response.json(
      { message: "Something went wrong. Please try again later." },
      { status: 500 },
    );
  }
};

export const config: Config = {
  path: "/auth/admin/login",
  method: "POST",
  // Slows down password guessing.
  rateLimit: { windowLimit: 5, windowSize: 60, aggregateBy: ["ip", "domain"] },
};
