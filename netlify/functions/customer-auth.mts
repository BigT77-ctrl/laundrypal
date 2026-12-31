import type { Config } from "@netlify/functions";
import { randomBytes } from "node:crypto";
import { eq } from "drizzle-orm";
import { db } from "../../db/index.js";
import { customers, customerSessions } from "../../db/schema.js";
import { hashToken } from "../lib/session.mjs";

// Phone sign-in for the customer app. Codes are sent and checked by Twilio Verify.

type Customer = typeof customers.$inferSelect;

class ApiError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

const accountExists = () =>
  new ApiError(409, "An account already exists for this phone number. Please sign in instead.");
const accountMissing = () =>
  new ApiError(401, "No account was found for this phone number. Please create an account first.");
const invalidCode = () => new ApiError(400, "The verification code is invalid or expired.");

function readText(body: Record<string, unknown>, field: string): string {
  const value = body[field];
  return typeof value === "string" ? value.trim() : "";
}

function readPhoneNumber(body: Record<string, unknown>): string {
  const phoneNumber = readText(body, "phoneNumber").replaceAll(" ", "");
  if (!/^\+[1-9]\d{7,14}$/.test(phoneNumber)) {
    throw new ApiError(400, "Use an international number, e.g. +2348012345678.");
  }
  return phoneNumber;
}

function readFullName(body: Record<string, unknown>): string {
  const fullName = readText(body, "fullName").replace(/\s+/g, " ");
  if (fullName.length < 2 || fullName.length > 80) {
    throw new ApiError(400, "Enter your full name (2 to 80 characters).");
  }
  return fullName;
}

function readCode(body: Record<string, unknown>): string {
  const code = readText(body, "code");
  if (!/^\d{4,10}$/.test(code)) throw new ApiError(400, "Enter the 4 to 10 digit code.");
  return code;
}

async function twilioVerify(resource: string, params: Record<string, string>) {
  const accountSid = process.env.TWILIO_ACCOUNT_SID;
  const authToken = process.env.TWILIO_AUTH_TOKEN;
  const serviceSid = process.env.TWILIO_VERIFY_SERVICE_SID;
  if (!accountSid || !authToken || !serviceSid) {
    console.error("Twilio Verify is not configured: a TWILIO_* environment variable is missing.");
    throw new ApiError(503, "Verification codes are not available right now. Please try again later.");
  }

  const response = await fetch(`https://verify.twilio.com/v2/Services/${serviceSid}/${resource}`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${Buffer.from(`${accountSid}:${authToken}`).toString("base64")}`,
    },
    body: new URLSearchParams(params),
    signal: AbortSignal.timeout(15_000),
  });
  const result = (await response.json()) as { status?: string; code?: number; message?: string };
  return { response, result };
}

async function sendCode(phoneNumber: string): Promise<void> {
  const { response, result } = await twilioVerify("Verifications", {
    To: phoneNumber,
    Channel: "sms",
  });
  if (response.ok) return;

  // Twilio error codes: https://www.twilio.com/docs/api/errors
  console.error(`Twilio could not send a code: HTTP ${response.status}, error ${result.code}`);
  if (response.status === 429) {
    throw new ApiError(429, "Too many codes requested. Please wait 10 minutes and try again.");
  }
  if (result.code === 60200 || result.code === 60205) {
    throw new ApiError(400, "This number can't receive SMS codes. Check it and try again.");
  }
  throw new ApiError(502, "We couldn't send a code to this number. Please try again later.");
}

async function checkCode(phoneNumber: string, code: string): Promise<void> {
  const { response, result } = await twilioVerify("VerificationCheck", {
    To: phoneNumber,
    Code: code,
  });
  if (response.ok && result.status === "approved") return;
  // Twilio answers 404 once a code has expired, been used, or been replaced.
  if (response.ok || response.status === 404) throw invalidCode();

  console.error(`Twilio could not check a code: HTTP ${response.status}, error ${result.code}`);
  if (response.status === 429) {
    throw new ApiError(429, "Too many attempts. Please wait 10 minutes and request a new code.");
  }
  throw new ApiError(502, "We couldn't check your code. Please try again later.");
}

async function findCustomer(phoneNumber: string): Promise<Customer | undefined> {
  const [customer] = await db
    .select()
    .from(customers)
    .where(eq(customers.phoneNumber, phoneNumber))
    .limit(1);
  return customer;
}

async function createSession(customer: Customer) {
  const accessToken = randomBytes(32).toString("base64url");
  await db.insert(customerSessions).values({
    tokenHash: hashToken(accessToken),
    customerId: customer.id,
  });
  return {
    accessToken,
    tokenType: "Bearer",
    customer: { fullName: customer.fullName, phoneNumber: customer.phoneNumber },
  };
}

async function handle(path: string, body: Record<string, unknown>): Promise<Response> {
  const phoneNumber = readPhoneNumber(body);

  switch (path) {
    case "/auth/register/otp": {
      readFullName(body);
      if (await findCustomer(phoneNumber)) throw accountExists();
      await sendCode(phoneNumber);
      return Response.json({ message: "Verification code sent." }, { status: 202 });
    }
    case "/auth/register/verify": {
      const fullName = readFullName(body);
      await checkCode(phoneNumber, readCode(body));
      const [customer] = await db
        .insert(customers)
        .values({ fullName, phoneNumber })
        .onConflictDoNothing()
        .returning();
      if (!customer) throw accountExists();
      return Response.json(await createSession(customer), { status: 201 });
    }
    case "/auth/login/otp": {
      if (!(await findCustomer(phoneNumber))) throw accountMissing();
      await sendCode(phoneNumber);
      return Response.json({ message: "Verification code sent." }, { status: 202 });
    }
    case "/auth/login/verify": {
      await checkCode(phoneNumber, readCode(body));
      const customer = await findCustomer(phoneNumber);
      if (!customer) throw accountMissing();
      return Response.json(await createSession(customer));
    }
    default:
      throw new ApiError(404, "Not found.");
  }
}

export default async (req: Request) => {
  try {
    const body: unknown = await req.json().catch(() => null);
    if (!body || typeof body !== "object") throw new ApiError(400, "Send a JSON object.");
    return await handle(new URL(req.url).pathname, body as Record<string, unknown>);
  } catch (error) {
    if (error instanceof ApiError) {
      return Response.json({ message: error.message }, { status: error.status });
    }
    console.error("Customer sign-in failed", error);
    return Response.json(
      { message: "Something went wrong. Please try again later." },
      { status: 500 },
    );
  }
};

export const config: Config = {
  path: ["/auth/register/otp", "/auth/register/verify", "/auth/login/otp", "/auth/login/verify"],
  method: "POST",
  // Each code costs money, so limit how fast one visitor can request them.
  rateLimit: { windowLimit: 10, windowSize: 60, aggregateBy: ["ip", "domain"] },
};
