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
