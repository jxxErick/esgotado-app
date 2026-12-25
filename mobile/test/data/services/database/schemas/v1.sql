CREATE TABLE "cached_events" ("id" TEXT NOT NULL, "position" INTEGER NOT NULL, "title" TEXT NOT NULL, "starts_at" TEXT NOT NULL, "venue_name" TEXT NOT NULL, "city" TEXT NOT NULL, "has_waiting_room" INTEGER NOT NULL CHECK ("has_waiting_room" IN (0, 1)), "price_from_in_cents" INTEGER NULL, "listed_for" TEXT NOT NULL, "listed_at" TEXT NOT NULL, PRIMARY KEY ("id"));

CREATE TABLE "settings" ("name" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("name"));
