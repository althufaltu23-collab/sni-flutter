-- ===========================================================================
-- OPTIONAL: relational equivalent of this project's data model.
--
-- This build does NOT use Postgres. It stores the same shapes in Netlify Blobs
-- (see docs/DATA-MODEL.md). This file exists so the business is not locked in:
-- if you later move to Supabase/Postgres, this is the schema the current code
-- maps onto, with row-level security policies that mirror the access rules the
-- API enforces today.
--
-- Nothing in netlify/functions reads this file.
-- ===========================================================================

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------- accounts --
create table app_users (
  id            uuid primary key default gen_random_uuid(),
  email         citext not null unique,
  name          text not null,
  mobile        text,
  role          text not null default 'customer' check (role in ('owner', 'customer')),
  password_hash text not null,           -- scrypt$salt$hash, produced by _lib/auth.mjs
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table sessions (
  token_hash  text primary key,          -- sha256 of the cookie token, never the token itself
  user_id     uuid not null references app_users (id) on delete cascade,
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null
);
create index sessions_user_idx on sessions (user_id);
create index sessions_expiry_idx on sessions (expires_at);

-- ------------------------------------------------------------------- menu ---
create table menu_categories (
  id          text primary key,
  name        text not null,
  sort_order  integer not null default 0,
  is_draft    boolean not null default false
);

create table dishes (
  id            uuid primary key default gen_random_uuid(),
  category_id   text not null references menu_categories (id) on delete restrict,
  name          text not null,
  description   text not null default '',
  ingredients   text not null default '',
  allergens     text not null default '',
  diet          text check (diet in ('veg', 'nonveg')),
  price         numeric(10, 2) check (price is null or price >= 0),  -- null = quotation only
  available     boolean not null default true,
  featured      boolean not null default false,
  image_key     text not null default '',
  sort_order    integer not null default 0,
  placeholder   boolean not null default false,
  is_draft      boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index dishes_category_idx on dishes (category_id, sort_order);

-- --------------------------------------------------------------- bookings ---
create table bookings (
  id                   uuid primary key default gen_random_uuid(),
  ref                  text not null unique,                 -- RMC-YYMMDD-XXXX
  customer_id          uuid references app_users (id) on delete set null,
  name                 text not null,
  mobile               text not null,
  email                text,
  event_date           date not null,
  event_type           text not null,
  location             text not null,
  guests               integer not null check (guests between 1 and 20000),
  special_requirements text not null default '',
  message              text not null default '',
  items_total          numeric(12, 2) not null default 0,
  has_quotation_only   boolean not null default false,
  status               text not null default 'new'
                       check (status in ('new','under_review','quoted','quote_accepted',
                                         'quote_declined','confirmed','completed','cancelled')),
  payment_status       text not null default 'not_due'
                       check (payment_status in ('not_due','due','pending_verification',
                                                 'partially_received','advance_received')),
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);
create index bookings_customer_idx on bookings (customer_id);
create index bookings_event_date_idx on bookings (event_date);
create index bookings_status_idx on bookings (status);

create table booking_items (
  id               uuid primary key default gen_random_uuid(),
  booking_id       uuid not null references bookings (id) on delete cascade,
  dish_id          uuid references dishes (id) on delete set null,
  name             text not null,          -- snapshot: menu names may change later
  category_id      text not null default '',
  qty              integer not null check (qty > 0),
  unit_price       numeric(10, 2),
  quotation_only   boolean not null default true
);
create index booking_items_booking_idx on booking_items (booking_id);

create table quotations (
  id              uuid primary key default gen_random_uuid(),
  booking_id      uuid not null unique references bookings (id) on delete cascade,
  per_plate       numeric(10, 2) not null check (per_plate > 0),
  guests          integer not null check (guests > 0),
  subtotal        numeric(12, 2) not null,
  extras_total    numeric(12, 2) not null default 0,
  discounts_total numeric(12, 2) not null default 0,
  total           numeric(12, 2) not null check (total >= 0),
  notes           text not null default '',
  valid_until     date,
  advance_percent integer not null default 50 check (advance_percent between 0 and 100),
  status          text not null default 'draft'
                  check (status in ('draft','sent','accepted','rejected')),
  sent_at         timestamptz,
  responded_at    timestamptz,
  created_by      text not null default '',
  updated_at      timestamptz not null default now()
);

create table quotation_lines (
  id           uuid primary key default gen_random_uuid(),
  quotation_id uuid not null references quotations (id) on delete cascade,
  kind         text not null check (kind in ('extra', 'discount')),
  label        text not null,
  amount       numeric(12, 2) not null
);

create table payments (
  id                 uuid primary key default gen_random_uuid(),
  booking_id         uuid not null references bookings (id) on delete cascade,
  amount             numeric(12, 2) not null default 0,
  utr                text not null,
  note               text not null default '',
  proof_key          text not null default '',
  status             text not null default 'pending'
                     check (status in ('pending','verified','rejected')),
  submitted_by       uuid references app_users (id) on delete set null,
  submitted_at       timestamptz not null default now(),
  verified_at        timestamptz,
  verified_by        text,
  verification_notes text not null default ''
);
create index payments_booking_idx on payments (booking_id, status);

create table booking_timeline (
  id         bigserial primary key,
  booking_id uuid not null references bookings (id) on delete cascade,
  at         timestamptz not null default now(),
  event      text not null,
  actor      text
);

-- ------------------------------------------------------- gallery / notices ---
create table gallery_items (
  id         uuid primary key default gen_random_uuid(),
  title      text not null default '',
  caption    text not null default '',
  category   text not null default 'food'
             check (category in ('food','events','breakfast','lunch','dinner','decoration')),
  image_key  text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table notifications (
  id          uuid primary key default gen_random_uuid(),
  type        text not null,
  title       text not null,
  body        text not null default '',
  audience    text not null check (audience in ('owner','customer')),
  customer_id uuid references app_users (id) on delete set null,
  booking_id  uuid references bookings (id) on delete cascade,
  is_read     boolean not null default false,
  email_sent  boolean not null default false,
  created_at  timestamptz not null default now()
);
create index notifications_audience_idx on notifications (audience, is_read);

create table settings (
  id                   integer primary key default 1 check (id = 1),  -- single row
  business_name        text not null,
  tagline              text not null default '',
  phone_primary        text not null,
  phone_secondary      text,
  whatsapp             text,
  email                text,
  service_areas        text[] not null default '{}',
  advance_percent      integer not null default 50,
  upi_id               text,
  bank                 jsonb not null default '{}',
  payment_instructions text not null default '',
  announcement         text not null default '',
  testimonials         jsonb not null default '[]',
  updated_at           timestamptz not null default now()
);

-- ===========================================================================
-- Row-level security: the same rules the API enforces, expressed in SQL.
-- Apply this block only if you move to Supabase and switch auth to Supabase Auth
-- (auth.uid() must then map to app_users.id).
-- ===========================================================================
-- alter table bookings        enable row level security;
-- alter table booking_items   enable row level security;
-- alter table payments        enable row level security;
-- alter table dishes          enable row level security;
-- alter table gallery_items   enable row level security;
-- alter table notifications   enable row level security;
--
-- create policy "public reads published dishes" on dishes
--   for select using (is_draft = false and available = true);
--
-- create policy "public reads gallery" on gallery_items
--   for select using (true);
--
-- create policy "customers read their own bookings" on bookings
--   for select using (customer_id = auth.uid());
--
-- create policy "owners read everything" on bookings
--   for select using (exists (select 1 from app_users u
--                             where u.id = auth.uid() and u.role = 'owner'));
--
-- create policy "customers submit payments on their own accepted bookings" on payments
--   for insert with check (exists (
--     select 1 from bookings b
--     join quotations q on q.booking_id = b.id
--     where b.id = payments.booking_id
--       and b.customer_id = auth.uid()
--       and q.status = 'accepted'));
--
-- create policy "only owners verify payments" on payments
--   for update using (exists (select 1 from app_users u
--                             where u.id = auth.uid() and u.role = 'owner'));
