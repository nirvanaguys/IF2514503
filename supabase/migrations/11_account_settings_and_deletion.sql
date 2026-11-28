-- ============================================================================
-- DaunKu - Migration 11: Pengaturan Akun & Hapus Akun Terpercaya (F17 / UC-020)
-- ============================================================================

-- 1. Tambah kolom preferensi & status akun pada profiles
alter table public.profiles
  add column if not exists account_status text not null default 'active'
    check (account_status in ('active', 'deactivated', 'deleted')),
  add column if not exists deleted_at timestamptz,
  add column if not exists deletion_reason text,
  add column if not exists notify_order_updates boolean not null default true,
  add column if not exists notify_care_reminders boolean not null default true,
  add column if not exists notify_promo boolean not null default false;

-- 2. Tabel audit penghapusan akun (menjaga jejak audit tanpa merusak riwayat transaksi)
create table if not exists public.account_deletion_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  reason text,
  retained_orders_count integer not null default 0,
  deleted_at timestamptz not null default now()
);

alter table public.account_deletion_logs enable row level security;

-- Hanya admin/service_role yang dapat membaca log audit penghapusan akun
drop policy if exists "Hanya admin membaca log penghapusan akun" on public.account_deletion_logs;
create policy "Hanya admin membaca log penghapusan akun"
  on public.account_deletion_logs for select
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role = 'admin'
    )
  );

-- 3. RPC Terpercaya untuk UC-020 Menghapus Akun Pengguna
-- Menerapkan konfirmasi teks 'HAPUS', anonimisasi profil, pembersihan data privat,
-- soft delete produk penjual, dan retensi data transaksi orders/order_items.
create or replace function public.request_account_deletion(
  p_confirmation text,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid;
  v_orders_count integer := 0;
begin
  v_uid := auth.uid();
  if v_uid is null then
    raise exception 'Pengguna harus login untuk menghapus akun.';
  end if;

  if upper(trim(coalesce(p_confirmation, ''))) <> 'HAPUS' then
    raise exception 'Konfirmasi tidak valid. Ketik HAPUS untuk melanjutkan.';
  end if;

  -- Hitung transaksi yang tetap dipertahankan demi integritas audit/legal
  select count(*) into v_orders_count
  from public.orders
  where buyer_id = v_uid;

  -- Catat log audit
  insert into public.account_deletion_logs (user_id, reason, retained_orders_count)
  values (v_uid, nullif(trim(coalesce(p_reason, '')), ''), v_orders_count);

  -- Anonimisasi profil pengguna
  update public.profiles
  set display_name = 'Pengguna Dihapus',
      phone = null,
      avatar_path = null,
      account_status = 'deleted',
      deleted_at = now(),
      deletion_reason = nullif(trim(coalesce(p_reason, '')), ''),
      notify_order_updates = false,
      notify_care_reminders = false,
      notify_promo = false,
      updated_at = now()
  where id = v_uid;

  -- Soft-delete produk penjual & nonaktifkan toko (agar snapshot transaksi lama utuh)
  update public.products
  set is_published = false,
      updated_at = now()
  where seller_id = v_uid;

  update public.seller_profiles
  set status = 'deactivated',
      updated_at = now()
  where user_id = v_uid;

  -- Bersihkan data personal non-audit
  delete from public.cart_items where user_id = v_uid;
  delete from public.wishlist_items where user_id = v_uid;
  delete from public.addresses where user_id = v_uid;
  delete from public.care_reminders where user_id = v_uid;
  delete from public.notifications where user_id = v_uid;

  return jsonb_build_object(
    'status', 'deleted',
    'retained_orders_count', v_orders_count
  );
end;
$$;

grant execute on function public.request_account_deletion(text, text) to authenticated;
