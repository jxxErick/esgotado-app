CREATE TABLE "cached_events" ("id" TEXT NOT NULL, "position" INTEGER NOT NULL, "title" TEXT NOT NULL, "starts_at" TEXT NOT NULL, "venue_name" TEXT NOT NULL, "city" TEXT NOT NULL, "has_waiting_room" INTEGER NOT NULL CHECK ("has_waiting_room" IN (0, 1)), "price_from_in_cents" INTEGER NULL, "listed_for" TEXT NOT NULL, "listed_at" TEXT NOT NULL, PRIMARY KEY ("id"));

CREATE TABLE "cached_tickets" ("id" TEXT NOT NULL, "position" INTEGER NOT NULL, "event_id" TEXT NOT NULL, "event_title" TEXT NOT NULL, "venue_name" TEXT NOT NULL, "city" TEXT NOT NULL, "starts_at" TEXT NOT NULL, "sector" TEXT NOT NULL, "row" TEXT NOT NULL, "number" INTEGER NOT NULL, "type" TEXT NOT NULL, "status" TEXT NOT NULL, "used_at" TEXT NULL, "code" TEXT NOT NULL, PRIMARY KEY ("id"));

CREATE TABLE "pending_items" ("id" TEXT NOT NULL, "kind" TEXT NOT NULL, "event_id" TEXT NOT NULL, "event_title" TEXT NOT NULL, "seat_count" INTEGER NOT NULL, "total_in_cents" INTEGER NULL, "expires_at" TEXT NOT NULL, "draft" TEXT NULL, "place" TEXT NULL, PRIMARY KEY ("id"));

CREATE TABLE "settings" ("name" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("name"));
