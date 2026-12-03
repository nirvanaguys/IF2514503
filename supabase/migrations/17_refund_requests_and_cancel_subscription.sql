-- ============================================================================
-- DaunKu - Migration 17: Pengajuan Refund, Pembatalan Paket & Notifikasi Otomatis
-- ============================================================================

-- 1. TABEL REFUND_REQUESTS — Pencatatan pengajuan pengembalian dana pesanan
create table if not exists public.refund_requests (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  payment_id uuid references public.payments(id) on delete set null,
  user_id uuid not null references auth.users(id) on delete cascade,
  amount integer not null check (amount >= 0),
  reason text not null,
  status text not null default 'pending_review'
    check (status in ('pending_review', 'approved', 'rejected', 'completed')),
  gateway_response jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_refund_requests_order_id
  on public.refund_requests (order_id, created_at desc);

create index if not exists idx_refund_requests_user_id
  on public.refund_requests (user_id, created_at desc);

alter table public.refund_requests enable row level security;

drop policy if exists "Pembeli melihat pengajuan refund sendiri" on public.refund_requests;
create policy "Pembeli melihat pengajuan refund sendiri"
  on public.refund_requests for select
  using (auth.uid() = user_id or public.is_admin());

drop policy if exists "Pembeli mengajukan refund sendiri" on public.refund_requests;
create policy "Pembeli mengajukan refund sendiri"
  on public.refund_requests for insert
  with check (auth.uid() = user_id);

drop policy if exists "Admin mengelola pengajuan refund" on public.refund_requests;
create policy "Admin mengelola pengajuan refund"
  on public.refund_requests for update
  using (public.is_admin());

-- 2. IZINKAN PEMBELI MENGAJUKAN REFUND PADA PESANAN BERSTATUS PAID / PROCESSING
drop policy if exists "Pembeli mengajukan refund pada pesanan berbayar" on public.orders;
create policy "Pembeli mengajukan refund pada pesanan berbayar"
  on public.orders for update
  using (auth.uid() = buyer_id and status in ('paid', 'processing'))
  with check (auth.uid() = buyer_id and status = 'refund_requested');

-- 3. TRIGGER NOTIFIKASI IN-APP OTOMATIS SAAT STATUS PESANAN BERUBAH
create or replace function public.notify_order_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_title text;
  v_body text;
  v_short_id text;
begin
  if new.status is not distinct from old.status then
    return new;
  end if;

  v_short_id := left(new.id::text, 8);

  if new.status = 'processing' then
    v_title := 'Pesanan Sedang Diproses';
    v_body := 'Pesanan #' || v_short_id || ' sedang disiapkan oleh penjual.';
  elsif new.status = 'shipped' then
    v_title := 'Pesanan Dikirim';
    v_body := 'Pesanan #' || v_short_id || ' telah dikirim. Konfirmasi "Pesanan Diterima" setelah paket tiba.';
  elsif new.status = 'delivered' then
    v_title := 'Pesanan Selesai';
    v_body := 'Pesanan #' || v_short_id || ' telah selesai. Anda kini dapat memberikan ulasan produk.';
  elsif new.status = 'refund_requested' then
    v_title := 'Pengajuan Refund Diterima';
    v_body := 'Pengajuan pengembalian dana untuk pesanan #' || v_short_id || ' sedang ditinjau.';
  elsif new.status = 'refunded' then
    v_title := 'Dana Berhasil Dikembalikan';
    v_body := 'Pengembalian dana untuk pesanan #' || v_short_id || ' telah selesai diproses.';
  else
    return new;
  end if;

  insert into public.notifications (user_id, type, title, body, reference_id)
  values (new.buyer_id, 'order', v_title, v_body, new.id::text);

  return new;
end;
$$;

drop trigger if exists trg_notify_order_status_change on public.orders;
create trigger trg_notify_order_status_change
  after update of status on public.orders
  for each row
  execute function public.notify_order_status_change();
