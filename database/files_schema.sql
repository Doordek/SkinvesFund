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

-- ผูกไฟล์แนบกับรายการคดี (uid ของแถวคดีในรอบเบิก)
alter table public.file_registry add column if not exists case_uid text;
create index if not exists file_registry_case_uid_idx on public.file_registry(case_uid);
