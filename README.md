# ระบบงานเอกสาร สภ.สาคู — เงินกองทุนสืบสวนฯ

เว็บแอปพลิเคชันสำหรับงานเอกสารราชการ 2 ระบบ ทำงานฝั่งเบราว์เซอร์ล้วน (static site) เชื่อมฐานข้อมูล Supabase

| ระบบ | ไฟล์ | หน้าที่ |
|---|---|---|
| หน้าแรก (พอร์ทัล) | `index.html` | รวมทางเข้าทั้ง 2 ระบบ |
| เอกสารเบิกเงินกองทุนฯ | `fund-system.html` | สร้างบันทึกขอเบิก/เชิญประชุม/รายงานประชุม/ใบสำคัญ/บัญชีคุม + แดชบอร์ด + คลังหมายจับ |
| บันทึกข้อความ | `memo-system.html` | ฟอร์มบันทึกข้อความ A4 ตราครุฑ + ส่งออก Word/PDF |

## Deploy (GitHub Pages)

ดูขั้นตอนละเอียดที่ไฟล์ [`คู่มือ-deploy.md`](./คู่มือ-deploy.md)

โดยสรุป: push โฟลเดอร์นี้ขึ้น GitHub → Settings → Pages → เลือก branch `main` / folder `/ (root)` → เว็บจะออนไลน์ที่ `https://<username>.github.io/<repo>/`

## ฐานข้อมูล (ตั้งค่าครั้งเดียว)

รันไฟล์ SQL ในโฟลเดอร์ `database/` ที่ Supabase → SQL Editor ตามลำดับ:

1. `schema.sql` — ตารางตั้งค่าหน่วยงาน + รอบเบิก
2. `memo_schema.sql` — ตารางบันทึกข้อความ
3. `auth_schema.sql` — เปิดระบบสมาชิก (จำกัดสิทธิ์เฉพาะผู้ล็อกอิน)
4. `warrants_schema.sql` — คลังหมายจับกลาง

จากนั้นปิด "Confirm email" ที่ Authentication → Providers → Email เพื่อให้ทีมสมัครแล้วใช้ได้ทันที

## ความปลอดภัย

- เข้าเว็บต้องล็อกอินก่อนเสมอ (Supabase Auth) ฐานข้อมูลบังคับสิทธิ์ที่เซิร์ฟเวอร์ด้วย Row Level Security
- คีย์ที่ฝังในหน้าเว็บเป็น **publishable key** ออกแบบมาให้เปิดเผยในฝั่ง client ได้ ข้อมูลถูกป้องกันด้วย RLS
- แนะนำ: หลังทีมสมัครครบแล้ว ปิดการสมัครสมาชิกใหม่ที่ Supabase → Authentication → Sign In / Providers → ปิด "Allow new users to sign up" เพื่อกันคนนอกสมัคร

## เทคโนโลยี

HTML/CSS/JS ล้วน (ไม่มี build step) · Supabase (Postgres + Auth) · docxtemplater · SheetJS · html-docx-js — โหลดไลบรารีจาก CDN
