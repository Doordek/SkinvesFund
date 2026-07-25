-- =====================================================================
--  แก้ปัญหา "เข้าระบบไม่ได้ / ฐานข้อมูลช้า" ในระบบรายงานสืบสวน
--  สาเหตุ: ระบบเดิมบันทึกอัตโนมัติถี่ (ทุก 2 วิ) และเก็บสแนปช็อตเวอร์ชัน
--         ที่มีรูปภาพ base64 ทั้งหมดซ้ำ ๆ ทำให้ตาราง inv_report_versions
--         ใหญ่มากจนฐานข้อมูลทำงานช้า/ค้าง และดึงโปรไฟล์ตอนล็อกอินไม่ทัน
--
--  วิธีใช้: เปิด Supabase → เมนู SQL Editor → วางสคริปต์นี้ทั้งหมด → กด Run
--          (เวอร์ชันแอปใหม่ลดการบันทึกลงแล้ว ปัญหานี้จะไม่กลับมาอีก)
-- =====================================================================

-- 1) ดูขนาดตารางก่อนล้าง (ไว้เทียบผล)
select
  (select count(*) from public.inv_report_versions)              as versions_before,
  pg_size_pretty(pg_total_relation_size('public.inv_report_versions')) as versions_size,
  pg_size_pretty(pg_total_relation_size('public.inv_reports'))         as reports_size;

-- 2) เก็บเฉพาะ 3 เวอร์ชันล่าสุดของแต่ละรายงาน ที่เหลือลบทิ้ง
--    (เวอร์ชันมีรูป base64 ก้อนใหญ่ ~7MB/เวอร์ชัน จึงเก็บเท่าที่จำเป็น)
with ranked as (
  select id,
         row_number() over (partition by report_id order by created_at desc) as rn
  from public.inv_report_versions
)
delete from public.inv_report_versions v
using ranked r
where v.id = r.id and r.rn > 3;

-- 3) คืนพื้นที่ให้ฐานข้อมูล (ทำให้เร็วขึ้นทันที)
vacuum full analyze public.inv_report_versions;
vacuum analyze public.inv_reports;

-- 4) ดูผลหลังล้าง
select
  (select count(*) from public.inv_report_versions)              as versions_after,
  pg_size_pretty(pg_total_relation_size('public.inv_report_versions')) as versions_size_after;
