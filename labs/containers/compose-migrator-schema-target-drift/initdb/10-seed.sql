-- First-boot seed for the booking database: schema version 1 plus sample rows.
create schema booking;
create table booking.bookings (
  id bigserial primary key,
  guest text not null,
  slot text not null
);
insert into booking.bookings(guest, slot) values
  ('Ines Marlow', '2026-03-02T18:00'),
  ('Tomasz Reyes', '2026-03-02T19:30'),
  ('Hana Okafor', '2026-03-03T12:15');
create table public.schema_migrations (
  version int primary key, checksum text not null, applied_at timestamptz not null default now());
insert into public.schema_migrations(version, checksum) values
  (1, 'fe3d7a51d8d4c1002a9039506fefcd6213280ba5ffd00e7bf7c26a6ef46b76c3');
