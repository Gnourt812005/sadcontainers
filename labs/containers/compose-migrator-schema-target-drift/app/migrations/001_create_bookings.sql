create schema booking;
create table booking.bookings (
  id bigserial primary key,
  guest text not null,
  slot text not null
);
