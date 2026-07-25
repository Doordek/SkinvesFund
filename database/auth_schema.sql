-- =====================================================================
-- เปิดระบบสมาชิก: จำกัดสิทธิ์ฐานข้อมูลเฉพาะผู้ที่ล็อกอินแล้วเท่านั้น
-- รันใน Supabase → SQL Editor → Run (รันหลังจาก schema.sql และ memo_schema.sql)
--
-- สำคัญ: แนะนำปิดการยืนยันอีเมล เพื่อให้ทีมสมัครแล้วใช้ได้ทันที
--   Dashboard → Authentication → Sign In / Providers → Email
--   → ปิดสวิตช์ "Confirm email" → Save
-- =====================================================================

-- ตารางโปรไฟล์สมาชิก (เก็บชื่อที่แสดง)
create table if not exists public.profiles (
  id         uuid primary key references auth.users(id) on delete cascade,
  full_name  text,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;

drop policy if exists "auth read profiles"  on public.profiles;
create policy "auth read profiles" on public.profiles
  for select to authenticated using (true);
drop policy if exists "own profile write" on public.profiles;
create policy "own profile write" on public.profiles
  for all to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- สร้างโปรไฟล์อัตโนมัติเมื่อมีสมาชิกใหม่
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''))
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- เปลี่ยนนโยบายทุกตาราง: จากเปิดกว้าง -> เฉพาะผู้ล็อกอิน (authenticated)
-- ---------------------------------------------------------------------
drop policy if exists "team all access settings" on public.app_settings;
drop policy if exists "auth all settings"        on public.app_settings;
create policy "auth all settings" on public.app_settings
  for all to authenticated using (true) with check (true);

drop policy if exists "team all access rounds" on public.rounds;
drop policy if exists "auth all rounds"        on public.rounds;
create policy "auth all rounds" on public.rounds
  for all to authenticated using (true) with check (true);

drop policy if exists "team all access memos" on public.official_memos;
drop policy if exists "auth all memos"        on public.official_memos;
create policy "auth all memos" on public.official_memos
  for all to authenticated using (true) with check (true);
