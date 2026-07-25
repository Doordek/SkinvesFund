# คู่มือนำเว็บขึ้นออนไลน์ด้วย GitHub Pages (ฟรี)

มี 2 วิธี เลือกวิธีใดวิธีหนึ่ง — **วิธี A ง่ายสุด ไม่ต้องใช้คำสั่ง** เหมาะกับทุกคน

---

## วิธี A — อัปโหลดผ่านเว็บ GitHub (แนะนำ ไม่ต้องพิมพ์คำสั่ง)

1. สมัคร/เข้าสู่ระบบ GitHub ที่ https://github.com (ฟรี)
2. กดปุ่ม **+** มุมขวาบน → **New repository**
3. ตั้งชื่อ repo เช่น `sakhu-docs` → เลือก **Public** → กด **Create repository**
4. ในหน้า repo ที่ว่างเปล่า กดลิงก์ **"uploading an existing file"**
5. ลากไฟล์ทั้งหมดในโฟลเดอร์นี้ (index.html, fund-system.html, memo-system.html, .nojekyll, โฟลเดอร์ database) เข้าไปวาง แล้วกด **Commit changes**
   - หมายเหตุ: ต้องลากไฟล์ `.nojekyll` เข้าไปด้วย (สำคัญ เพื่อให้ Pages แสดงผลถูกต้อง)
6. ไปที่ **Settings** (แท็บบนสุดของ repo) → เมนูซ้าย **Pages**
7. หัวข้อ "Build and deployment" → Source เลือก **Deploy from a branch** → Branch เลือก **main** / โฟลเดอร์ **/ (root)** → กด **Save**
8. รอ 1–2 นาที รีเฟรชหน้า Pages จะขึ้น URL สีเขียว เช่น
   `https://<ชื่อผู้ใช้>.github.io/sakhu-docs/`
9. เปิด URL นั้น = เว็บออนไลน์แล้ว 🎉 แชร์ให้ทีมได้เลย

---

## วิธี B — ผ่าน Git command line (สำหรับผู้ที่ถนัดคำสั่ง)

โฟลเดอร์นี้ init git และ commit ไว้ให้แล้ว เหลือแค่เชื่อม GitHub แล้ว push:

```bash
# 1. สร้าง repo เปล่าบน github.com ก่อน (ตั้งชื่อ เช่น sakhu-docs, เลือก Public, ไม่ต้องติ๊ก README)

# 2. ในโฟลเดอร์นี้ รันคำสั่ง (แทน <username> และชื่อ repo ด้วยของจริง)
git remote add origin https://github.com/<username>/sakhu-docs.git
git branch -M main
git push -u origin main

# 3. เปิด GitHub Pages
#    ไปที่ repo → Settings → Pages → Source: Deploy from a branch
#    → Branch: main / (root) → Save
```

ถ้า push แล้วถามรหัสผ่าน ให้ใช้ **Personal Access Token** แทนรหัสผ่าน
(สร้างที่ github.com → Settings → Developer settings → Personal access tokens → Generate new token → ให้สิทธิ์ repo)

---

## การอัปเดตเว็บภายหลัง (เมื่อ Claude ปรับปรุงระบบให้)

- **วิธี A:** เข้า repo บน GitHub → กดไฟล์ที่จะแก้ → ปุ่มดินสอ (แก้ไข) หรือ **Add file → Upload files** เอาไฟล์ใหม่วางทับ → Commit
- **วิธี B:** เอาไฟล์ใหม่วางทับในโฟลเดอร์ แล้วรัน:
  ```bash
  git add -A && git commit -m "อัปเดตระบบ" && git push
  ```

เว็บจะอัปเดตอัตโนมัติภายใน 1–2 นาทีหลัง push/commit

---

## สิ่งที่ต้องทำครั้งเดียวก่อนใช้งานจริง (ฐานข้อมูล)

1. ที่ Supabase → SQL Editor รันไฟล์ในโฟลเดอร์ `database/` ตามลำดับ:
   `schema.sql` → `memo_schema.sql` → `auth_schema.sql` → `warrants_schema.sql`
2. Authentication → Providers → Email → ปิด **Confirm email** → Save
3. (หลังทีมสมัครครบ) Authentication → ปิด **Allow new users to sign up** เพื่อกันคนนอก

---

## หมายเหตุเรื่องโดเมน

- ค่าเริ่มต้นได้ URL ฟรีแบบ `username.github.io/repo` ใช้งานได้ทันที
- ถ้าต้องการชื่อโดเมนของหน่วยงานเอง (เช่น `docs.sakhu.police.go.th`) ทำได้ที่ Settings → Pages → Custom domain (ต้องมีสิทธิ์จัดการ DNS ของโดเมนนั้น) — แจ้ง Claude ช่วยตั้งค่าได้
