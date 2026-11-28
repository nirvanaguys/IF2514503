-- ============================================================================
-- DaunKu - Migration 16: Penamaan Paket Pro/Ultra & Konfirmasi Pesanan Diterima
-- ============================================================================

-- 1. Perbarui penamaan paket langganan menjadi Pro Bulanan & Ultra Tahunan
update public.subscription_plans
set
  name = 'Pro Bulanan',
  description = 'Paket Pro Bulanan — 50 diagnosis per bulan'
where slug = 'monthly';

update public.subscription_plans
set
  name = 'Ultra Tahunan',
  description = 'Paket Ultra Tahunan — Diagnosis tanpa batas'
where slug = 'yearly';

-- 2. Izinkan pembeli menyelesaikan pesanan miliknya yang sudah berstatus 'shipped'
drop policy if exists "Pembeli menyelesaikan pesanannya yang sudah dikirim" on public.orders;
create policy "Pembeli menyelesaikan pesanannya yang sudah dikirim"
  on public.orders for update
  using (auth.uid() = buyer_id and status = 'shipped')
  with check (auth.uid() = buyer_id and status = 'delivered');
