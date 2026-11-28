-- ============================================================================
-- DaunKu - Migration 12: Pembayaran Sandbox Gateway & Webhook Idempotency (F10)
-- ============================================================================

-- 1. PAYMENTS — Catatan transaksi pembayaran terverifikasi server
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid references public.orders(id) on delete set null,
  subscription_id uuid references public.user_subscriptions(id) on delete set null,
  provider text not null default 'midtrans_sandbox',
  payment_method text not null default 'bca_va',
  external_id text not null unique,
  provider_transaction_id text,
  amount integer not null check (amount >= 0),
  currency text not null default 'IDR',
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'failed', 'expired', 'cancelled', 'refunded')),
  payment_url text,
  va_number text,
  qr_string text,
  expires_at timestamptz,
  paid_at timestamptz,
  raw_metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- Minimal salah satu target harus terisi
  constraint payments_target_check check (order_id is not null or subscription_id is not null)
);

create index if not exists idx_payments_user_id on public.payments (user_id, created_at desc);
create index if not exists idx_payments_order_id on public.payments (order_id);
create index if not exists idx_payments_subscription_id on public.payments (subscription_id);

alter table public.payments enable row level security;

-- Pengguna HANYA dapat membaca ringkasan pembayarannya sendiri.
-- INSERT & UPDATE status pembayaran DILARANG dari klien (hanya lewat Edge Function / service_role).
drop policy if exists "Pengguna membaca pembayarannya sendiri" on public.payments;
create policy "Pengguna membaca pembayarannya sendiri"
  on public.payments for select
  using (auth.uid() = user_id);

drop policy if exists "Admin membaca semua pembayaran" on public.payments;
create policy "Admin membaca semua pembayaran"
  on public.payments for select
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  );

-- 2. PAYMENT_WEBHOOK_EVENTS — Log idempotency & audit verifikasi signature webhook
create table if not exists public.payment_webhook_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  event_key text not null unique,
  external_id text,
  event_status text,
  signature_verified boolean not null default false,
  payload jsonb not null default '{}'::jsonb,
  processed_at timestamptz not null default now()
);

alter table public.payment_webhook_events enable row level security;

-- Tidak ada policy SELECT/INSERT/UPDATE untuk role authenticated/anon:
-- hanya service_role (Edge Function webhook) yang dapat mengakses tabel ini.
