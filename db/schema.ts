import { doublePrecision, integer, pgTable, serial, text, timestamp } from "drizzle-orm/pg-core";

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

export const orders = pgTable("orders", {
  id: text().primaryKey(),
  customerId: integer("customer_id")
    .notNull()
    .references(() => customers.id, { onDelete: "cascade" }),
  service: text().notNull(),
  // One of: new, confirmed, washing, ready, picked_up, delivered.
  status: text().notNull().default("new"),
  address: text().notNull(),
  // Last known rider position, set once a rider has the order.
  riderLatitude: doublePrecision("rider_latitude"),
  riderLongitude: doublePrecision("rider_longitude"),
  createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
});
