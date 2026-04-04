-- ==========================================
-- DELIGHT KITCHEN - SUPABASE SCHEMA (LATEST)
-- ==========================================

-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- ==========================================
-- ENUMS
-- ==========================================

create type public.user_role     as enum ('customer', 'handler', 'admin');
create type public.item_type     as enum ('veg', 'non_veg');
create type public.item_quantity as enum ('full', 'half');
create type public.meal_session  as enum ('morning', 'evening');
create type public.order_status  as enum ('pending', 'delivered', 'cancelled');
create type public.transaction_type as enum ('deposit', 'deduction', 'refund');

-- ==========================================
-- TABLES
-- ==========================================

-- PROFILES (Public user data, mirrors Auth UID)
create table public.profiles (
  id         uuid references auth.users not null primary key,
  email      text,
  full_name  text,
  phone      text,
  address    text,
  role       public.user_role default 'customer',
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Auto-create profile on signup
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, email, full_name, phone, role)
  values (
    new.id,
    new.email,
    new.raw_user_meta_data->>'full_name',
    new.raw_user_meta_data->>'phone',
    'customer'
  );
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- WALLETS (One per user)
create table public.wallets (
  id         uuid default uuid_generate_v4() primary key,
  user_id    uuid references public.profiles(id) not null unique,
  balance    numeric(10, 2) default 0.00 not null CHECK (balance >= 0),
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- TIFFIN PACKAGES (Menu / Plans)
create table public.tiffin_packages (
  id          uuid default uuid_generate_v4() primary key,
  name        text not null,
  description text,
  price_full  numeric(10, 2) not null,
  price_half  numeric(10, 2) not null,
  type        public.item_type not null,
  is_active   boolean default true
);

-- ANNOUNCEMENTS
create table public.announcements (
  id         uuid default uuid_generate_v4() primary key,
  title      text not null,
  message    text not null,
  created_by uuid references public.profiles(id),
  is_active  boolean default true,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- SUBSCRIPTIONS (User to Plan)
create table public.subscriptions (
  id                 uuid default uuid_generate_v4() primary key,
  user_id            uuid references public.profiles(id) not null,
  tiffin_package_id  uuid references public.tiffin_packages(id),

  is_custom          boolean default false,
  custom_preferences jsonb,

  quantity   public.item_quantity default 'full',
  session    public.meal_session  default 'morning',

  start_date date default CURRENT_DATE,
  end_date   date,

  status     text default 'active', -- active, paused, cancelled, expired

  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- LEAVES (Dates to skip delivery)
-- status: pending | approved | rejected
create table public.leaves (
  id         uuid default uuid_generate_v4() primary key,
  user_id    uuid references public.profiles(id) not null,
  date       date not null,
  session    public.meal_session,       -- null means 'full day'
  reason     text,
  status     text default 'pending',    -- pending | approved | rejected
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique(user_id, date, session)
);

-- ORDERS (Daily entries generated from active subscriptions)
create table public.orders (
  id                uuid default uuid_generate_v4() primary key,
  user_id           uuid references public.profiles(id) not null,
  date              date not null,
  session           public.meal_session not null,   -- morning | evening

  subscription_id   uuid references public.subscriptions(id),
  tiffin_package_id uuid references public.tiffin_packages(id),

  item_type  public.item_type     not null,
  quantity   public.item_quantity not null,

  status     public.order_status default 'pending',

  cost       numeric(10, 2) not null default 0, -- 0 for prepaid monthly

  is_guest_order boolean default false,
  guest_name     text,

  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- TRANSACTIONS (Wallet ledger)
create table public.transactions (
  id              uuid default uuid_generate_v4() primary key,
  wallet_id       uuid references public.wallets(id) not null,
  amount          numeric(10, 2) not null,
  type            public.transaction_type not null,
  description     text,
  related_order_id uuid references public.orders(id),
  created_at      timestamp with time zone default timezone('utc'::text, now()) not null
);

-- APP NOTIFICATIONS (Inbox-style)
create table public.app_notifications (
  id         uuid default uuid_generate_v4() primary key,
  user_id    uuid references public.profiles(id) not null,
  title      text not null,
  message    text not null,
  is_read    boolean default false,
  type       text default 'info', -- 'order', 'wallet', 'system'
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ORDER FEEDBACK (Ratings)
create table public.order_feedback (
  id         uuid default uuid_generate_v4() primary key,
  order_id   uuid references public.orders(id) not null unique,
  rating     integer check (rating >= 1 and rating <= 5),
  comments   text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ==========================================
-- ROW LEVEL SECURITY
-- ==========================================

alter table public.profiles          enable row level security;
alter table public.wallets           enable row level security;
alter table public.orders            enable row level security;
alter table public.transactions      enable row level security;
alter table public.subscriptions     enable row level security;
alter table public.leaves            enable row level security;
alter table public.announcements     enable row level security;
alter table public.app_notifications enable row level security;
alter table public.order_feedback    enable row level security;

-- Profiles
create policy "Users can view own profile"   on public.profiles for select using (auth.uid() = id);
create policy "Users can update own profile" on public.profiles for update using (auth.uid() = id);
create policy "Users can insert own profile" on public.profiles for insert with check (auth.uid() = id);
create policy "Admins can view all profiles" on public.profiles for select using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Admins can update all profiles" on public.profiles for update using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);

-- Wallets
create policy "Users can view own wallet"   on public.wallets for select using (auth.uid() = user_id);
create policy "Users can update own wallet" on public.wallets for update using (auth.uid() = user_id);
create policy "Users can insert own wallet" on public.wallets for insert with check (auth.uid() = user_id);

-- Orders
create policy "Users can view own orders" on public.orders for select using (auth.uid() = user_id);
create policy "Admins can view all orders" on public.orders for select using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Admins can update all orders" on public.orders for update using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Admins can delete orders" on public.orders for delete using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Service role can insert orders" on public.orders for insert with check (true);

-- Subscriptions
create policy "Users can view own subscriptions"   on public.subscriptions for select using (auth.uid() = user_id);
create policy "Users can update own subscriptions" on public.subscriptions for update using (auth.uid() = user_id);
create policy "Users can insert own subscriptions" on public.subscriptions for insert with check (auth.uid() = user_id);
create policy "Admins can view all subscriptions" on public.subscriptions for select using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Admins can update all subscriptions" on public.subscriptions for update using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);

-- Leaves
create policy "Users can view own leaves"   on public.leaves for select using (auth.uid() = user_id);
create policy "Users can insert own leaves" on public.leaves for insert with check (auth.uid() = user_id);
create policy "Users can delete own leaves" on public.leaves for delete using (auth.uid() = user_id);
create policy "Admins can view all leaves"  on public.leaves for select using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Admins can update all leaves" on public.leaves for update using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);

-- Transactions
create policy "Users can view own transactions" on public.transactions for select using (
  exists (select 1 from public.wallets w where w.id = transactions.wallet_id and w.user_id = auth.uid())
);

-- Announcements
create policy "Everyone can view announcements"  on public.announcements for select using (true);
create policy "Admins can create announcements"  on public.announcements for insert with check (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);
create policy "Admins can update announcements" on public.announcements for update using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);

-- Notifications
create policy "Users manage own notifications" on public.app_notifications
  for all using (auth.uid() = user_id);
create policy "Admins can insert notifications" on public.app_notifications
  for insert with check (true); -- Allow backend/admin to send notifications to any user

-- Order Feedback
create policy "Users manage own feedback" on public.order_feedback
  for insert with check (
    exists (select 1 from public.orders o where o.id = order_id and o.user_id = auth.uid())
  );
create policy "Users view own feedback" on public.order_feedback
  for select using (
    exists (select 1 from public.orders o where o.id = order_id and o.user_id = auth.uid())
  );

-- Tiffin Packages (public read)
create policy "Public view menu" on public.tiffin_packages for select using (true);
create policy "Admins can manage packages" on public.tiffin_packages for all using (
  (select role from public.profiles where id = auth.uid()) = 'admin'
);

-- ==========================================
-- REALTIME (Enable for StreamBuilders in Flutter)
-- ==========================================

alter publication supabase_realtime add table public.app_notifications;
alter publication supabase_realtime add table public.leaves;
alter publication supabase_realtime add table public.orders;

-- ==========================================
-- SEED DATA (Run only once on a fresh database)
-- ==========================================

-- Clear any old packages first if needed:
-- UPDATE public.tiffin_packages SET is_active = false;

insert into public.tiffin_packages (name, description, price_full, price_half, type, is_active)
values
  ('Full Veg',                 'Complete vegetarian meal plan',     3200.00, 2500.00, 'veg',     true),
  ('Half Veg',                 'Light vegetarian meal plan',        2500.00, 2000.00, 'veg',     true),
  ('Full Non-Veg',             'Complete non-vegetarian meal plan', 3200.00, 2500.00, 'non_veg', true),
  ('Half Non-Veg',             'Light non-vegetarian meal plan',    2500.00, 2000.00, 'non_veg', true),
  ('Customised Premium Tiffin','Custom premium meal plan',         6000.00, 6000.00, 'veg',     true);

-- ==========================================
-- HOW TO CREATE AN ADMIN USER
-- ==========================================
-- 1. Sign up a new user normally in the App (e.g., admin@delight.com).
-- 2. Run the block below in the Supabase SQL Editor:

/*
update public.profiles
set role = 'admin'
where email = 'admin@delight.com';  -- <--- CHANGE THIS

update auth.users
set raw_user_meta_data = jsonb_set(
  coalesce(raw_user_meta_data, '{}'::jsonb),
  '{role}',
  '"admin"'
)
where email = 'admin@delight.com';  -- <--- CHANGE THIS
*/
