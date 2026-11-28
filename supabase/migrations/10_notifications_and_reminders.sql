-- ============================================================================
-- DaunKu - Migration 10: Notifikasi & Pengingat Perawatan Tanaman (F16)
-- ============================================================================

-- 1. CARE_REMINDERS — Jadwal pengingat perawatan tanaman per pengguna
create table if not exists public.care_reminders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  plant_name text not null,
  activity_type text not null default 'siram'
    check (activity_type in ('siram', 'pupuk', 'semprot_hama', 'pangkas', 'repotting', 'lainnya')),
  title text not null,
  notes text,
  scheduled_at timestamptz not null,
  repeat_rule text not null default 'none'
    check (repeat_rule in ('none', 'daily', 'every_2_days', 'weekly', 'biweekly', 'monthly')),
  is_active boolean not null default true,
  is_completed boolean not null default false,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_care_reminders_user_schedule
  on public.care_reminders (user_id, scheduled_at asc);

alter table public.care_reminders enable row level security;

drop policy if exists "Pengguna mengelola pengingat perawatan sendiri" on public.care_reminders;
create policy "Pengguna mengelola pengingat perawatan sendiri"
  on public.care_reminders for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 2. NOTIFICATIONS — Riwayat notifikasi dalam aplikasi per pengguna
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null default 'system'
    check (type in ('order', 'payment', 'diagnosis', 'reminder', 'subscription', 'system')),
  title text not null,
  body text not null,
  reference_id text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_created
  on public.notifications (user_id, created_at desc);

alter table public.notifications enable row level security;

drop policy if exists "Pengguna membaca notifikasi sendiri" on public.notifications;
create policy "Pengguna membaca notifikasi sendiri"
  on public.notifications for select
  using (auth.uid() = user_id);

drop policy if exists "Pengguna menandai notifikasi sendiri terbaca" on public.notifications;
create policy "Pengguna menandai notifikasi sendiri terbaca"
  on public.notifications for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Pengguna menghapus notifikasi sendiri" on public.notifications;
create policy "Pengguna menghapus notifikasi sendiri"
  on public.notifications for delete
  using (auth.uid() = user_id);

drop policy if exists "Pengguna membuat notifikasi aktivitas sendiri" on public.notifications;
create policy "Pengguna membuat notifikasi aktivitas sendiri"
  on public.notifications for insert
  with check (auth.uid() = user_id);
