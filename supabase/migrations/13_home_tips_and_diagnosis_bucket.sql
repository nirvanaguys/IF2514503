-- ============================================================================
-- DaunKu - Migration 13: Tips Perawatan Harian & Storage Bucket Diagnosis
-- ============================================================================

-- 1. DAILY_CARE_TIPS — Tips perawatan tanaman nyata untuk halaman Beranda
create table if not exists public.daily_care_tips (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  content text not null,
  category text not null default 'umum',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.daily_care_tips enable row level security;

drop policy if exists "Tips perawatan aktif dapat dibaca publik" on public.daily_care_tips;
create policy "Tips perawatan aktif dapat dibaca publik"
  on public.daily_care_tips for select
  using (is_active = true);

-- Seed tips perawatan awal bila tabel masih kosong
insert into public.daily_care_tips (title, content, category)
select v.title, v.content, v.category
from (
  values
    ('Waktu Penyiraman Ideal', 'Siram tanaman pada pagi hari antara pukul 06.00–09.00 agar air cepat terserap akar dan daun sempat mengering sebelum malam sehingga mencegah jamur bercak daun.', 'penyiraman'),
    ('Cek Kelembapan Media Tanam', 'Masukkan ujung jari sedalam 2–3 cm ke media tanam sebelum menyiram. Jika masih terasa lembap, tunda penyiraman untuk mencegah busuk akar.', 'media_tanam'),
    ('Pencahayaan Tidak Langsung', 'Tanaman hias tropis seperti Monstera, Aglaonema, dan Philodendron tumbuh optimal pada cahaya terang tidak langsung agar daun tidak terbakar.', 'cahaya'),
    ('Sirkulasi Udara Ruangan', 'Pastikan tanaman dalam ruangan mendapat sirkulasi udara yang baik untuk menekan risiko kutu putih dan embun tepung pada permukaan daun.', 'pencegahan_hama'),
    ('Pemupukan Teratur', 'Berikan pupuk organik cair dosis ringan setiap 2 minggu sekali selama masa pertumbuhan aktif, dan hindari pemupukan berlebih saat tanaman stres.', 'pemupukan'),
    ('Bersihkan Debu Daun', 'Lap permukaan daun secara lembut dengan kain lembap setiap 1–2 minggu sekali agar proses fotosintesis berlangsung maksimal.', 'perawatan_daun'),
    ('Sterilkan Alat Pangkas', 'Selalu bersihkan gunting pangkas dengan alkohol sebelum memotong daun bergejala penyakit agar infeksi tidak menyebar ke tanaman lain.', 'sanitasi')
) as v(title, content, category)
where not exists (select 1 from public.daily_care_tips limit 1);

-- 2. STORAGE BUCKET 'diagnosis' — Menyimpan foto daun diagnosis pengguna
insert into storage.buckets (id, name, public)
values ('diagnosis', 'diagnosis', true)
on conflict (id) do nothing;

drop policy if exists "Pengguna dapat mengunggah foto diagnosis sendiri" on storage.objects;
create policy "Pengguna dapat mengunggah foto diagnosis sendiri"
  on storage.objects for insert
  with check (
    bucket_id = 'diagnosis'
    and auth.role() = 'authenticated'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "Foto diagnosis dapat dibaca pemilik atau publik bucket" on storage.objects;
create policy "Foto diagnosis dapat dibaca pemilik atau publik bucket"
  on storage.objects for select
  using (
    bucket_id = 'diagnosis'
    and (auth.uid()::text = (storage.foldername(name))[1] or auth.role() = 'authenticated')
  );

drop policy if exists "Pengguna dapat menghapus foto diagnosis sendiri" on storage.objects;
create policy "Pengguna dapat menghapus foto diagnosis sendiri"
  on storage.objects for delete
  using (
    bucket_id = 'diagnosis'
    and auth.uid()::text = (storage.foldername(name))[1]
  );
