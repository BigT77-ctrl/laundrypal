import { doublePrecision, integer, numeric, pgTable, serial, text, timestamp } from "drizzle-orm/pg-core";

export const customers = pgTable("customers", {
  id: serial().primaryKey(),
  fullName: text("full_name").notNull(),
  phoneNumber: text("phone_number").notNull().unique(),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});

export const customerSessions = pgTable("customer_sessions", {
  // SHA-256 of the access token, so a leaked table can't be used to sign in.
  tokenHash: text("token_hash").primaryKey(),
  customerId: integer("customer_id")
    .notNull()
    .references(() => customers.id, { onDelete: "cascade" }),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});

export const vendors = pgTable("vendors", {
  id: serial().primaryKey(),
  businessName: text("business_name").notNull(),
  email: text().notNull().unique(),
  passwordSalt: text("password_salt").notNull(),
  passwordHash: text("password_hash").notNull(),
  // Where riders collect finished orders.
  address: text(),
  // One of: pending, approved, blocked. Only approved vendors can sign in.
  status: text().notNull().default("pending"),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});

export const vendorSessions = pgTable("vendor_sessions", {
  // SHA-256 of the access token, as in customer_sessions.
  tokenHash: text("token_hash").primaryKey(),
  vendorId: integer("vendor_id")
    .notNull()
    .references(() => vendors.id, { onDelete: "cascade" }),
  expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
});

export const riders = pgTable("riders", {
  id: serial().primaryKey(),
  fullName: text("full_name").notNull(),
  email: text().notNull().unique(),
  passwordSalt: text("password_salt").notNull(),
  passwordHash: text("password_hash").notNull(),
  // One of: pending, approved, blocked. Only approved riders can sign in.
  status: text().notNull().default("pending"),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});

export const riderSessions = pgTable("rider_sessions", {
  // SHA-256 of the access token, as in customer_sessions.
  tokenHash: text("token_hash").primaryKey(),
  riderId: integer("rider_id")
    .notNull()
    .references(() => riders.id, { onDelete: "cascade" }),
  expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
});

export const orders = pgTable("orders", {
  id: text().primaryKey(),
  customerId: integer("customer_id")
    .notNull()
    .references(() => customers.id, { onDelete: "cascade" }),
  // The laundry handling the order, once an admin has assigned one.
  vendorId: integer("vendor_id").references(() => vendors.id, { onDelete: "set null" }),
  // The rider delivering the order, once one has accepted it.
  riderId: integer("rider_id").references(() => riders.id, { onDelete: "set null" }),
  // What the rider earns in naira. Kept per order, so changing the fee leaves
  // earlier deliveries alone. Empty while no fee has been set.
  riderFee: numeric("rider_fee", { precision: 12, scale: 2, mode: "number" }),
  service: text().notNull(),
  // One of: new, confirmed, washing, ready, picked_up, delivered.
  status: text().notNull().default("new"),
  address: text().notNull(),
  // Price in naira.
  total: numeric({ precision: 12, scale: 2, mode: "number" }).notNull().default(0),
  pickupWindow: text("pickup_window"),
  // Last known rider position, set once a rider has the order.
  riderLatitude: doublePrecision("rider_latitude"),
  riderLongitude: doublePrecision("rider_longitude"),
  deliveredAt: timestamp("delivered_at", { withTimezone: true }),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
});

export const adminSessions = pgTable("admin_sessions", {
  // SHA-256 of the access token, as in customer_sessions.
  tokenHash: text("token_hash").primaryKey(),
  expiresAt: timestamp("expires_at", { withTimezone: true }).notNull(),
});

// Business settings an admin can change. Holds a single row, with id 1.
export const settings = pgTable("settings", {
  id: integer().primaryKey().default(1),
  // What a rider earns for each delivery, in naira.
  riderFee: numeric("rider_fee", { precision: 12, scale: 2, mode: "number" }),
});
