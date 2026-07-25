-- =====================================================================
-- ระบบเอกสารเบิกเงินกองทุนสืบสวนฯ — Supabase Database Schema
-- วิธีใช้: เปิด Supabase → SQL Editor → วางโค้ดทั้งหมดนี้ → กด Run
-- =====================================================================

-- ตารางตั้งค่าหน่วยงาน (มีแถวเดียว id=1)
create table if not exists public.app_settings (
  id         smallint primary key check (id = 1),
  data       jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- ตารางรอบการเบิก/การประชุม (ข้อมูลรอบ + รายการคดีเก็บใน data)
create table if not exists public.rounds (
  id         uuid primary key default gen_random_uuid(),
  data       jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ดัชนีช่วยค้นหารอบตามครั้งที่ประชุม
create index if not exists rounds_meeting_idx
  on public.rounds ((data->>'meeting_no'), (data->>'meeting_year'));

-- ---------------------------------------------------------------------
-- Row Level Security
-- เปิด RLS และอนุญาตให้ผู้ถือ anon key ของโปรเจกต์อ่าน/เขียนได้
-- (เหมาะกับทีมเดียวกันใช้ร่วมกัน — อย่าเผยแพร่ไฟล์เว็บ/คีย์ให้บุคคลภายนอก
--  ถ้าต้องการความปลอดภัยระดับบัญชีผู้ใช้ ให้เปิดใช้ Supabase Auth เพิ่มภายหลัง)
-- ---------------------------------------------------------------------
alter table public.app_settings enable row level security;
alter table public.rounds       enable row level security;

drop policy if exists "team all access settings" on public.app_settings;
create policy "team all access settings" on public.app_settings
  for all using (true) with check (true);

drop policy if exists "team all access rounds" on public.rounds;
create policy "team all access rounds" on public.rounds
  for all using (true) with check (true);

-- แถวตั้งค่าเริ่มต้น
insert into public.app_settings (id, data) values (1, '{}'::jsonb)
on conflict (id) do nothing;
