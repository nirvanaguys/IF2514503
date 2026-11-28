-- ============================================================================
-- DaunKu - Migration 14: Perbaikan RLS Rekusi (42P17), Storage Avatars & Seed Produk
-- ============================================================================

-- 1. PERBAIKI INFINITE RECURSION (42P17) PADA PROFILES & POLICY ADMIN
-- Fungsi SECURITY DEFINER membaca profiles tanpa memicu loop RLS.
create or replace function public.is_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

grant execute on function public.is_admin() to authenticated, anon;

-- Perbarui policy SELECT pada profiles
drop policy if exists "Admin membaca semua profil" on public.profiles;
create policy "Admin membaca semua profil"
  on public.profiles for select
  using (auth.uid() = id or public.is_admin());

-- Pastikan policy UPDATE & INSERT pemilik pada profiles bersih
drop policy if exists "Profil dapat diupdate oleh pemilik" on public.profiles;
create policy "Profil dapat diupdate oleh pemilik"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- Perbarui policy admin di tabel lain agar memakai public.is_admin()
drop policy if exists "Admin melihat semua laporan" on public.product_reports;
create policy "Admin melihat semua laporan"
  on public.product_reports for select
  using (public.is_admin());

drop policy if exists "Admin mengupdate laporan" on public.product_reports;
create policy "Admin mengupdate laporan"
  on public.product_reports for update
  using (public.is_admin());

drop policy if exists "Admin mengelola tindakan moderasi" on public.moderation_actions;
create policy "Admin mengelola tindakan moderasi"
  on public.moderation_actions for all
  using (public.is_admin());

drop policy if exists "Admin melihat semua pesanan" on public.orders;
create policy "Admin melihat semua pesanan"
  on public.orders for select
  using (public.is_admin());

drop policy if exists "Admin melihat semua order items" on public.order_items;
create policy "Admin melihat semua order items"
  on public.order_items for select
  using (public.is_admin());

drop policy if exists "Admin mengelola produk" on public.products;
create policy "Admin mengelola produk"
  on public.products for update
  using (public.is_admin());

drop policy if exists "Admin membaca semua pembayaran" on public.payments;
create policy "Admin membaca semua pembayaran"
  on public.payments for select
  using (public.is_admin());

drop policy if exists "Hanya admin membaca log penghapusan akun" on public.account_deletion_logs;
create policy "Hanya admin membaca log penghapusan akun"
  on public.account_deletion_logs for select
  using (public.is_admin());

-- 2. STORAGE BUCKET 'avatars' UNTUK FOTO PROFIL (F03)
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "Foto profil dapat dilihat publik" on storage.objects;
create policy "Foto profil dapat dilihat publik"
  on storage.objects for select
  using (bucket_id = 'avatars');

drop policy if exists "Pengguna dapat mengunggah foto profil sendiri" on storage.objects;
create policy "Pengguna dapat mengunggah foto profil sendiri"
  on storage.objects for insert
  with check (
    bucket_id = 'avatars'
    and auth.role() = 'authenticated'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Pengguna dapat memperbarui foto profil sendiri" on storage.objects;
create policy "Pengguna dapat memperbarui foto profil sendiri"
  on storage.objects for update
  using (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Pengguna dapat menghapus foto profil sendiri" on storage.objects;
create policy "Pengguna dapat menghapus foto profil sendiri"
  on storage.objects for delete
  using (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

-- 3. PASTIKAN KATEGORI & PRODUK NYATA TERSEDIA UNTUK MARKETPLACE & TES CHECKOUT
insert into public.categories (name, slug, icon, is_active)
values
  ('Pupuk Organik', 'pupuk-organik', 'eco', true),
  ('Pestisida & Anti-Jamur', 'pestisida-anti-jamur', 'pest_control', true),
  ('Media Tanam', 'media-tanam', 'grass', true),
  ('Alat & Pot', 'alat-pot', 'yard', true)
on conflict (slug) do update set name = excluded.name, is_active = true;

do $$
declare
  v_seller_id uuid;
  v_cat_pupuk uuid;
  v_cat_pestisida uuid;
  v_cat_media uuid;
  v_cat_alat uuid;
  v_product_count integer;
begin
  select id into v_seller_id from auth.users order by created_at asc limit 1;
  select count(*) into v_product_count from public.products;

  if v_seller_id is not null then
    -- Pastikan seller_profiles tersedia untuk penjual awal
    insert into public.seller_profiles (user_id, store_name, description, status)
    values (
      v_seller_id,
      'Kebun Berkah Official',
      'Penyedia nutrisi, pestisida organik, media tanam, dan perlengkapan kebun tepercaya.',
      'active'
    )
    on conflict (user_id) do nothing;

    if v_product_count = 0 then
      select id into v_cat_pupuk from public.categories where slug = 'pupuk-organik';
      select id into v_cat_pestisida from public.categories where slug = 'pestisida-anti-jamur';
      select id into v_cat_media from public.categories where slug = 'media-tanam';
      select id into v_cat_alat from public.categories where slug = 'alat-pot';

      insert into public.products (
        seller_id, category_id, name, description, price, stock, image_paths, is_published, rating, review_count
      )
      values
        (
          v_seller_id,
          v_cat_pestisida,
          'Fungisida Organik Neem Oil 250ml',
          'Formula konsentrat minyak mimba murni untuk mengendalikan jamur daun, bercak hitam, embun tepung, serta hama kutu putih secara organik dan ramah lingkungan.',
          35000,
          25,
          array['https://images.unsplash.com/photo-1615485290382-441e4d049cb5?auto=format&fit=crop&w=400&q=80'],
          true,
          4.9,
          128
        ),
        (
          v_seller_id,
          v_cat_pupuk,
          'Pupuk Daun NPK Spray 500ml',
          'Pupuk cair siap semprot kaya nutrisi nitrogen, fosfor, dan kalium seimbang untuk merangsang pertumbuhan tunas baru dan mempertebal daun tanaman hias.',
          28000,
          30,
          array['https://images.unsplash.com/photo-1585336261026-c73c24b6f1ea?auto=format&fit=crop&w=400&q=80'],
          true,
          4.8,
          94
        ),
        (
          v_seller_id,
          v_cat_media,
          'Media Tanam Premium Aroid 2kg',
          'Campuran porous terdiri dari kulit pinus terfermentasi, perlite, coco chunk, dan pumice yang sangat ideal untuk Monstera, Philodendron, dan Anthurium.',
          22000,
          20,
          array['https://images.unsplash.com/photo-1463936575829-25148e1db1b8?auto=format&fit=crop&w=400&q=80'],
          true,
          4.9,
          210
        ),
        (
          v_seller_id,
          v_cat_pestisida,
          'Insektisida Nabati Ekstrak Daun 200ml',
          'Ekstrak alami daun mimba dan serai wangi yang efektif membasmi thrips, kutu daun, dan tungau tanpa merusak daun tanaman hias.',
          32500,
          12,
          array['https://images.unsplash.com/photo-1584308666744-24d5c474f2ae?auto=format&fit=crop&w=400&q=80'],
          true,
          4.7,
          75
        ),
        (
          v_seller_id,
          v_cat_alat,
          'Gunting Dahan Stainless Pruning Shear',
          'Gunting pangkas berkualitas tinggi berbahan stainless steel SK-5 yang tajam, awet, dan nyaman digenggam untuk merapikan dahan dan daun kering.',
          45000,
          15,
          array['https://images.unsplash.com/photo-1416879595882-3373a0480b5b?auto=format&fit=crop&w=400&q=80'],
          true,
          4.9,
          160
        ),
        (
          v_seller_id,
          v_cat_alat,
          'Pot Terakota Natural Diameter 15cm',
          'Pot tanah liat bakar dengan sirkulasi udara optimal dan lubang drainase untuk mencegah busuk akar pada tanaman sukulen dan aroid.',
          18000,
          40,
          array['https://images.unsplash.com/photo-1485955900006-10f4d324d411?auto=format&fit=crop&w=400&q=80'],
          true,
          4.6,
          88
        );
    end if;
  end if;
end $$;
