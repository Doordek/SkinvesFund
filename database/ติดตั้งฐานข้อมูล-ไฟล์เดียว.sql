-- ★ ติดตั้งฐานข้อมูลระบบงานเอกสาร สภ.สาคู — ไฟล์เดียวจบ ★
-- Supabase → SQL Editor → วางทั้งหมด → Run


-- ======================================================================
-- ส่วนที่ 1/5 — ตารางหลัก
-- ======================================================================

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

-- ======================================================================
-- ส่วนที่ 2/5 — บันทึกข้อความ
-- ======================================================================

-- =====================================================================
-- ระบบสร้างฟอร์มบันทึกข้อความ (Official Thai Government Memo Generator)
-- รันใน Supabase → SQL Editor → Run (โปรเจกต์เดียวกับระบบกองทุนได้เลย)
-- =====================================================================

create table if not exists public.official_memos (
  id            bigint generated always as identity primary key,
  agency_name   varchar(255),
  doc_number    varchar(50),
  doc_date      date,
  subject       varchar(255),
  send_to       varchar(255),
  enclosures    jsonb not null default '[]'::jsonb,   -- array ของสิ่งที่ส่งมาด้วย
  body_content  text,                                  -- HTML สุดท้ายหลังผู้ใช้ปรับแต่ง
  sign_name     varchar(155),
  sign_position varchar(155),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists official_memos_subject_idx on public.official_memos (subject);
create index if not exists official_memos_date_idx    on public.official_memos (doc_date desc);

alter table public.official_memos enable row level security;

drop policy if exists "team all access memos" on public.official_memos;
create policy "team all access memos" on public.official_memos
  for all using (true) with check (true);

-- ======================================================================
-- ส่วนที่ 3/5 — ระบบสมาชิก
-- ======================================================================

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

-- ======================================================================
-- ส่วนที่ 4/5 — คลังหมายจับ
-- ======================================================================

-- =====================================================================
-- ตาราง Warrants: คลังหมายจับกลางของหน่วย (แยกสถานะจับได้/จับไม่ได้)
-- รันใน Supabase → SQL Editor → Run (รันหลัง auth_schema.sql)
-- =====================================================================

create table if not exists public.warrants (
  id           bigint generated always as identity primary key,
  suspect      varchar(255) not null,          -- ชื่อ-สกุลผู้ต้องหา
  id_card      varchar(20),                    -- เลขบัตรประชาชน
  warrant_no   varchar(50),                    -- เลขหมายจับ
  case_no      varchar(50),                    -- เลขคดี
  court        varchar(255),                   -- ศาลที่ออกหมาย
  charge       text,                           -- ข้อหา/ฐานความผิด
  warrant_date varchar(50),                    -- วันที่หมายมีผล
  expire_date  varchar(50),                    -- วันที่หมายสิ้นสุด
  status       varchar(30) not null default 'หลบหนี'
               check (status in ('จับได้','หลบหนี','ยกเลิกหมาย','อื่นๆ')),
  arrest_date  varchar(50),                    -- วันที่จับกุม (ถ้าจับได้)
  note         text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (warrant_no, suspect)
);

create index if not exists warrants_status_idx  on public.warrants (status);
create index if not exists warrants_suspect_idx on public.warrants (suspect);

alter table public.warrants enable row level security;
drop policy if exists "auth all warrants" on public.warrants;
create policy "auth all warrants" on public.warrants
  for all to authenticated using (true) with check (true);

-- ======================================================================
-- ส่วนที่ 5/5 — อนุมัติ+สิทธิ์+โปรไฟล์
-- ======================================================================

-- =====================================================================
-- ระบบอนุมัติสมาชิก + กำหนดสิทธิ์ (แก้ช่องโหว่คนนอกสมัครแล้วเข้าใช้ได้ทันที)
-- รันใน Supabase → SQL Editor → Run (รันหลัง auth_schema.sql และ warrants_schema.sql)
--
-- หลังรันไฟล์นี้:
--   • คนสมัครใหม่จะเป็นสถานะ "รออนุมัติ" (pending) เข้าดู/แก้ข้อมูลไม่ได้จนกว่าแอดมินอนุมัติ
--   • แอดมินอนุมัติ/ปฏิเสธ และตั้งสิทธิ์ (แอดมิน/ผู้ใช้) ได้จากแท็บ "จัดการสมาชิก" ในระบบกองทุน
-- =====================================================================

-- 1) เพิ่มคอลัมน์สถานะ/สิทธิ์/อีเมล ในตารางโปรไฟล์
alter table public.profiles add column if not exists status text not null default 'pending';
alter table public.profiles add column if not exists role   text not null default 'user';
alter table public.profiles add column if not exists email  text;

do $$ begin
  alter table public.profiles add constraint profiles_status_chk check (status in ('pending','approved','rejected'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.profiles add constraint profiles_role_chk check (role in ('admin','user'));
exception when duplicate_object then null; end $$;

-- 2) ฟังก์ชันช่วยเช็กสิทธิ์ (SECURITY DEFINER = ข้าม RLS กันลูปในนโยบาย)
create or replace function public.is_approved()
returns boolean language sql security definer stable set search_path = public as $$
  select exists(select 1 from public.profiles
                where id = auth.uid() and status = 'approved');
$$;

create or replace function public.is_admin()
returns boolean language sql security definer stable set search_path = public as $$
  select exists(select 1 from public.profiles
                where id = auth.uid() and role = 'admin' and status = 'approved');
$$;

-- 3) สร้างโปรไฟล์อัตโนมัติเมื่อสมัคร (เก็บอีเมล + ตั้งสถานะ pending)
--    ใส่ username เผื่อกรณีตาราง profiles เดิมมีคอลัมน์นี้แบบ NOT NULL
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  begin
    insert into public.profiles (id, username, full_name, email, status, role)
    values (new.id,
            coalesce(nullif(new.raw_user_meta_data->>'full_name',''), split_part(new.email,'@',1), new.id::text),
            coalesce(new.raw_user_meta_data->>'full_name',''),
            new.email, 'pending', 'user')
    on conflict (id) do update set email = excluded.email;
  exception when undefined_column then
    -- ตาราง profiles ไม่มีคอลัมน์ username (กรณีติดตั้งใหม่) -> insert แบบไม่มี username
    insert into public.profiles (id, full_name, email, status, role)
    values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), new.email, 'pending', 'user')
    on conflict (id) do update set email = excluded.email;
  end;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 3.5) กันสมัครล้มเหลว: ถ้าตาราง profiles เดิมมีคอลัมน์ username แบบ NOT NULL/UNIQUE
--      (ระบบเราไม่ใช้ username — ปลด NOT NULL และลบ UNIQUE เพื่อไม่ให้คนชื่อซ้ำสมัครไม่ได้)
do $$ begin
  alter table public.profiles alter column username drop not null;
exception when undefined_column then null; end $$;
do $$
declare c text;
begin
  for c in select conname from pg_constraint
           where conrelid='public.profiles'::regclass and contype='u'
             and pg_get_constraintdef(oid) ilike '%username%'
  loop execute format('alter table public.profiles drop constraint %I', c); end loop;
exception when undefined_table then null; end $$;

-- 4) นโยบายตาราง profiles
alter table public.profiles enable row level security;
-- ★ ลบ policy เก่า/ที่เป็นช่องโหว่ทั้งหมด (สำคัญ: "update own profile"/"insert own profile"
--   จะทำให้ผู้ใช้แก้สถานะตัวเองเป็น approved/admin ได้ = อนุมัติตัวเอง ต้องลบทิ้ง)
drop policy if exists "auth read profiles"     on public.profiles;
drop policy if exists "own profile write"      on public.profiles;
drop policy if exists "read own profile"       on public.profiles;
drop policy if exists "admin read profiles"    on public.profiles;
drop policy if exists "admin manage profiles"  on public.profiles;
drop policy if exists "update own profile"     on public.profiles;
drop policy if exists "insert own profile"     on public.profiles;
drop policy if exists "admin update all profiles" on public.profiles;
drop policy if exists "admin read all profiles"   on public.profiles;

-- ผู้ใช้อ่านโปรไฟล์ตัวเองได้ (เพื่อให้หน้าเว็บเช็กสถานะรออนุมัติ)
-- อ่านโปรไฟล์: ของตัวเอง หรือเป็นแอดมิน (รวมเป็น policy เดียว + (select auth.uid()) เพื่อประสิทธิภาพ)
drop policy if exists "profiles select" on public.profiles;
create policy "profiles select" on public.profiles
  for select to authenticated using ( id = (select auth.uid()) or public.is_admin() );
-- แอดมินอนุมัติ/ปฏิเสธ/ตั้งสิทธิ์ได้ (ผู้ใช้ทั่วไปแก้สถานะตัวเองไม่ได้ = กันอนุมัติตัวเอง)
create policy "admin manage profiles" on public.profiles
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- 5) เปลี่ยนนโยบายตารางข้อมูล: จาก "ล็อกอินก็พอ" -> "ต้องเป็นสมาชิกที่อนุมัติแล้ว"
drop policy if exists "auth all settings" on public.app_settings;
drop policy if exists "approved settings" on public.app_settings;
create policy "approved settings" on public.app_settings
  for all to authenticated using (public.is_approved()) with check (public.is_approved());

drop policy if exists "auth all rounds" on public.rounds;
drop policy if exists "approved rounds" on public.rounds;
create policy "approved rounds" on public.rounds
  for all to authenticated using (public.is_approved()) with check (public.is_approved());

drop policy if exists "auth all memos" on public.official_memos;
drop policy if exists "approved memos" on public.official_memos;
create policy "approved memos" on public.official_memos
  for all to authenticated using (public.is_approved()) with check (public.is_approved());

drop policy if exists "auth all warrants" on public.warrants;
drop policy if exists "approved warrants" on public.warrants;
create policy "approved warrants" on public.warrants
  for all to authenticated using (public.is_approved()) with check (public.is_approved());

-- 5.5) จำกัดสิทธิ์เรียกฟังก์ชัน (ความปลอดภัยเพิ่มเติมตาม Supabase advisor)
--   handle_new_user เป็น trigger เท่านั้น -> ตัดสิทธิ์เรียกตรงทุก role
revoke execute on function public.handle_new_user() from public, anon, authenticated;
--   is_admin/is_approved ใช้ภายใน RLS โดย authenticated เท่านั้น -> ตัด anon
revoke execute on function public.is_admin()    from public, anon;
revoke execute on function public.is_approved() from public, anon;
grant  execute on function public.is_admin()    to authenticated;
grant  execute on function public.is_approved() to authenticated;

-- =====================================================================
-- 6) ★★ ตั้งแอดมินคนแรก (สำคัญ ทำครั้งเดียว) ★★
--    ให้สมัครสมาชิกในเว็บด้วยอีเมลของคุณก่อน 1 ครั้ง แล้วแก้อีเมลบรรทัดล่างเป็นของคุณ
--    จากนั้นรันเฉพาะคำสั่งนี้ซ้ำอีกครั้ง (หรือรันทั้งไฟล์ก็ได้)
-- =====================================================================
update public.profiles
   set role = 'admin', status = 'approved'
 where email = 'story.ome@gmail.com';   -- << เปลี่ยนเป็นอีเมลแอดมินของคุณ

-- =====================================================================
-- 7) รายละเอียดโปรไฟล์ (เบอร์โทร + รูปโปรไฟล์) + ฟังก์ชันแก้โปรไฟล์ตัวเอง
--    ผู้ใช้แก้ได้เฉพาะ ชื่อ/เบอร์/ตำแหน่ง/รูป — ห้ามแตะ status/role (กันอนุมัติตัวเอง)
-- =====================================================================
alter table public.profiles add column if not exists phone      text;
alter table public.profiles add column if not exists avatar_url text;
do $$ begin alter table public.profiles add column if not exists "position" text; exception when others then null; end $$;

create or replace function public.update_my_profile(
  p_full_name text, p_phone text, p_position text, p_avatar_url text
) returns void language plpgsql security definer set search_path = public as $$
begin
  update public.profiles
     set full_name  = coalesce(nullif(p_full_name,''), full_name),
         phone      = p_phone,
         "position" = p_position,
         avatar_url = p_avatar_url,
         updated_at = now()
   where id = auth.uid();
end $$;
revoke execute on function public.update_my_profile(text,text,text,text) from public, anon;
grant  execute on function public.update_my_profile(text,text,text,text) to authenticated;

-- ============================================================
-- ส่วนที่ 6: คลังไฟล์แนบ + ลบสมาชิก (จาก files_schema.sql)
-- ============================================================
-- ============================================================
-- คลังไฟล์แนบ (หมายจับ / บันทึกจับกุม / เอกสารประกอบ) + ลบสมาชิก
-- รันไฟล์นี้ใน Supabase SQL Editor (รันซ้ำได้ ไม่พังของเดิม)
-- ต้องรัน approval_schema.sql ก่อน (ใช้ฟังก์ชัน is_approved / is_admin)
-- ============================================================

-- ตารางทะเบียนไฟล์
create table if not exists public.file_registry (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null default 'อื่นๆ',
  ref_text text,
  storage_path text not null unique,
  size_bytes bigint,
  mime text,
  uploaded_by uuid references auth.users(id) on delete set null,
  uploader_name text,
  created_at timestamptz default now()
);
alter table public.file_registry enable row level security;

drop policy if exists "approved read files" on public.file_registry;
create policy "approved read files" on public.file_registry
  for select to authenticated using (public.is_approved());
drop policy if exists "approved add files" on public.file_registry;
create policy "approved add files" on public.file_registry
  for insert to authenticated with check (public.is_approved() and uploaded_by = (select auth.uid()));
drop policy if exists "owner or admin delete files" on public.file_registry;
create policy "owner or admin delete files" on public.file_registry
  for delete to authenticated
  using (public.is_approved() and (uploaded_by = (select auth.uid()) or public.is_admin()));

-- Storage bucket (private, จำกัด 50MB/ไฟล์)
insert into storage.buckets (id, name, public, file_size_limit)
values ('case-files', 'case-files', false, 52428800)
on conflict (id) do update set file_size_limit = excluded.file_size_limit;

drop policy if exists "approved read case-files" on storage.objects;
create policy "approved read case-files" on storage.objects
  for select to authenticated
  using (bucket_id = 'case-files' and public.is_approved());
drop policy if exists "approved upload case-files" on storage.objects;
create policy "approved upload case-files" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'case-files' and public.is_approved());
drop policy if exists "owner or admin delete case-files" on storage.objects;
create policy "owner or admin delete case-files" on storage.objects
  for delete to authenticated
  using (bucket_id = 'case-files' and public.is_approved() and (owner = (select auth.uid()) or public.is_admin()));

-- แอดมินลบสมาชิก (ลบโปรไฟล์ — ห้ามลบตัวเอง)
drop policy if exists "admin delete profiles" on public.profiles;
create policy "admin delete profiles" on public.profiles
  for delete to authenticated
  using (public.is_admin() and id <> (select auth.uid()));

-- ============================================================
-- ส่วนที่ 7: แจ้งเตือนผ่าน LINE (จาก notify_schema.sql)
-- ============================================================
-- ============================================================
-- ตั้งค่าแจ้งเตือนผ่าน LINE (Messaging API) — แถวเดียว id=1
-- อ่าน/แก้ได้เฉพาะแอดมิน · Edge Function "line-notify" เป็นผู้ส่งจริง
-- รันไฟล์นี้ใน Supabase SQL Editor (รันซ้ำได้)
-- ============================================================
create table if not exists public.notify_settings (
  id int primary key default 1 check (id = 1),
  enabled boolean not null default false,
  line_token text,
  line_target text,
  notify_login boolean not null default false,
  notify_signup boolean not null default true,
  updated_at timestamptz default now()
);
alter table public.notify_settings enable row level security;
drop policy if exists "admin manage notify settings" on public.notify_settings;
create policy "admin manage notify settings" on public.notify_settings
  for all to authenticated using (public.is_admin()) with check (public.is_admin());
insert into public.notify_settings (id) values (1) on conflict (id) do nothing;

-- ผูกไฟล์แนบกับรายการคดี (uid ของแถวคดีในรอบเบิก)
alter table public.file_registry add column if not exists case_uid text;
create index if not exists file_registry_case_uid_idx on public.file_registry(case_uid);

-- ============================================================
-- ส่วนที่ 8: ระบบทำรายงานการสืบสวน (จาก reports_schema.sql)
-- ============================================================
-- ============================================================
-- ระบบทำรายงานการสืบสวน: เอกสาร + ประวัติเวอร์ชัน (ย้อนกลับได้)
-- รันใน Supabase SQL Editor (รันซ้ำได้) — ต้องรัน approval_schema.sql ก่อน
-- ============================================================
create table if not exists public.inv_reports (
  id uuid primary key default gen_random_uuid(),
  title text not null default 'รายงานการสืบสวน (ไม่มีชื่อ)',
  data jsonb not null default '{}'::jsonb,
  owner_id uuid references auth.users(id) on delete set null,
  owner_name text,
  updated_at timestamptz default now(),
  created_at timestamptz default now()
);
alter table public.inv_reports enable row level security;
drop policy if exists "approved read reports" on public.inv_reports;
create policy "approved read reports" on public.inv_reports for select to authenticated using (public.is_approved());
drop policy if exists "approved insert reports" on public.inv_reports;
create policy "approved insert reports" on public.inv_reports for insert to authenticated with check (public.is_approved() and owner_id = (select auth.uid()));
drop policy if exists "owner or admin update reports" on public.inv_reports;
create policy "owner or admin update reports" on public.inv_reports for update to authenticated using (public.is_approved() and (owner_id = (select auth.uid()) or public.is_admin())) with check (public.is_approved());
drop policy if exists "owner or admin delete reports" on public.inv_reports;
create policy "owner or admin delete reports" on public.inv_reports for delete to authenticated using (public.is_approved() and (owner_id = (select auth.uid()) or public.is_admin()));

create table if not exists public.inv_report_versions (
  id uuid primary key default gen_random_uuid(),
  report_id uuid references public.inv_reports(id) on delete cascade,
  data jsonb not null,
  note text,
  saved_by uuid references auth.users(id) on delete set null,
  saved_name text,
  created_at timestamptz default now()
);
alter table public.inv_report_versions enable row level security;
create index if not exists inv_versions_report_idx on public.inv_report_versions(report_id, created_at desc);
drop policy if exists "approved read versions" on public.inv_report_versions;
create policy "approved read versions" on public.inv_report_versions for select to authenticated using (public.is_approved());
drop policy if exists "approved add versions" on public.inv_report_versions;
create policy "approved add versions" on public.inv_report_versions for insert to authenticated with check (public.is_approved() and saved_by = (select auth.uid()));
drop policy if exists "owner or admin delete versions" on public.inv_report_versions;
create policy "owner or admin delete versions" on public.inv_report_versions for delete to authenticated using (public.is_approved() and (saved_by = (select auth.uid()) or public.is_admin()));

-- ============================================================
-- ส่วนที่ 9: สิทธิ์การเข้าถึงแต่ละระบบ (null/ว่าง = เข้าได้ทุกระบบ)
-- ============================================================
alter table public.profiles add column if not exists allowed_apps text[];
