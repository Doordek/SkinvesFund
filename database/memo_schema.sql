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
