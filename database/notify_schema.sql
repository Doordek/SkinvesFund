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
