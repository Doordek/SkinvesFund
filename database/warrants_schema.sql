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
