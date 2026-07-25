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
-- สิทธิ์การเข้าถึงระบบต่อสมาชิก (null/ว่าง = ทุกระบบ; ค่า: fund, report, memo)
alter table public.profiles add column if not exists allowed_apps text[];
