CREATE TABLE "orders" (
	"id" text PRIMARY KEY,
	"customer_id" integer NOT NULL,
	"service" text NOT NULL,
	"status" text DEFAULT 'new' NOT NULL,
	"address" text NOT NULL,
	"rider_latitude" double precision,
	"rider_longitude" double precision,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "orders" ADD CONSTRAINT "orders_customer_id_customers_id_fkey" FOREIGN KEY ("customer_id") REFERENCES "customers"("id") ON DELETE CASCADE;