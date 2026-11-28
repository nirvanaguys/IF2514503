-- ============================================================================
-- DaunKu - Migration 15: Perbaikan RLS Infinite Recursion (42P17) pada orders & order_items
-- ============================================================================
-- Masalah:
--   Policy SELECT pada `orders` mengecek `order_items`, sedangkan policy SELECT
--   pada `order_items` mengecek `orders`. Keduanya saling memanggil sehingga
--   PostgreSQL memunculkan error 42P17 (infinite recursion) saat checkout atau
--   membaca daftar pesanan.
--
-- Solusi:
--   Gunakan fungsi helper SECURITY DEFINER agar pengecekan kepemilikan tidak
--   memicu loop RLS antar tabel.

create or replace function public.is_order_seller(p_order_id uuid)
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1
    from public.order_items oi
    where oi.order_id = p_order_id
      and oi.seller_id = auth.uid()
  );
$$;

create or replace function public.is_order_buyer(p_order_id uuid)
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1
    from public.orders o
    where o.id = p_order_id
      and o.buyer_id = auth.uid()
  );
$$;

grant execute on function public.is_order_seller(uuid) to authenticated, anon;
grant execute on function public.is_order_buyer(uuid) to authenticated, anon;

-- Perbarui policy pada public.orders agar tidak memicu loop ke public.order_items
drop policy if exists "Penjual melihat pesanan terkait produknya" on public.orders;
create policy "Penjual melihat pesanan terkait produknya"
  on public.orders for select
  using (public.is_order_seller(id));

drop policy if exists "Penjual memperbarui status pesanan terkait" on public.orders;
create policy "Penjual memperbarui status pesanan terkait"
  on public.orders for update
  using (public.is_order_seller(id));

-- Izinkan pembeli membatalkan pesanannya sendiri selama status masih pending_payment
drop policy if exists "Pembeli membatalkan pesanannya yang belum dibayar" on public.orders;
create policy "Pembeli membatalkan pesanannya yang belum dibayar"
  on public.orders for update
  using (auth.uid() = buyer_id and status = 'pending_payment')
  with check (auth.uid() = buyer_id and status = 'cancelled');

-- Perbarui policy pada public.order_items agar tidak memicu loop ke public.orders
drop policy if exists "Akses order item untuk pembeli dan penjual terkait" on public.order_items;
create policy "Akses order item untuk pembeli dan penjual terkait"
  on public.order_items for select
  using (auth.uid() = seller_id or public.is_order_buyer(order_id));

drop policy if exists "Pembeli membuat order items" on public.order_items;
create policy "Pembeli membuat order items"
  on public.order_items for insert
  with check (public.is_order_buyer(order_id));
