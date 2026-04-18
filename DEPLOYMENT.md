# TH-LOTTO Deployment Guide

## ขั้นตอนการ Deploy บน Vercel

### 1. รัน SQL Fix ใน Supabase (สำคัญ!)

เข้าไปที่ Supabase Dashboard → SQL Editor → รันไฟล์ `schema_fix.sql` ทั้งหมด

```bash
# หรือ copy SQL จาก schema_fix.sql ไปรันใน Supabase Dashboard
```

### 2. ตั้งค่า Environment Variables

สร้างไฟล์ `.env` จาก `.env.example`:

```bash
cp .env.example .env
```

แก้ไขค่าใน `.env`:

```env
VITE_SUPABASE_URL=https://your-project.supabase.co
VITE_SUPABASE_ANON_KEY=your-anon-key-here
```

### 3. Deploy บน Vercel

#### วิธีที่ 1: ผ่าน Vercel CLI

```bash
# ติดตั้ง Vercel CLI
npm i -g vercel

# Login
vercel login

# Deploy
vercel --prod
```

#### วิธีที่ 2: ผ่าน GitHub + Vercel Dashboard

1. Push code ขึ้น GitHub
2. เข้า https://vercel.com
3. Import Project → เลือก GitHub repo
4. ตั้งค่า:
   - Framework Preset: `Vite`
   - Build Command: `npm run build`
   - Output Directory: `dist`
5. Add Environment Variables:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY`
6. Deploy!

### 4. ตั้งค่า Supabase (ถ้าจำเป็น)

#### Authentication Settings
- ใน Supabase Dashboard → Authentication → Settings
- เปิด "Enable Email Confirmations" เป็น OFF (ถ้าใช้ PIN login)
- Site URL: ใส่ URL ของ Vercel (https://your-app.vercel.app)

#### CORS Settings
- ใน Supabase Dashboard → API → Settings
- Add allowed origin: `https://your-app.vercel.app`

### 5. ทดสอบ

หลัง Deploy ทดสอบหน้าต่างๆ:

- [ ] หน้า Login `/login`
- [ ] หน้า Home `/`
- [ ] หน้า Wallet `/wallet`
- [ ] หน้า Lottery List `/lottery-list`
- [ ] หน้า Betting `/betting`

### 6. แก้ไขปัญหาที่พบบ่อย

#### ปัญหา: "Failed to fetch"
- ตรวจสอบ CORS settings ใน Supabase
- ตรวจสอบ Environment Variables ใน Vercel

#### ปัญหา: "Table not found"
- รัน `schema_fix.sql` ให้ครบทุก statement
- ตรวจสอบว่า SQL รันสำเร็จ (ไม่มี error)

#### ปัญหา: "RPC function not found"
- ตรวจสอบว่า RPC functions ถูกสร้างใน Supabase
- รันเฉพาะส่วน RPC functions ใน `schema_fix.sql` อีกครั้ง

---

## ไฟล์ที่ถูกแก้ไข

| ไฟล์ | การแก้ไข |
|------|----------|
| `schema_fix.sql` | สร้างใหม่ - เพิ่มตารางและ RPC functions |
| `src/pages/Withdraw.jsx` | แก้บั๊ก profile import |
| `src/services/api.js` | เปลี่ยน lottery_types → lottery_markets |
| `src/lib/bets.js` | แก้ queries ให้ตรง schema |
| `src/lib/finance.js` | แก้ชื่อตาราง deposits/withdrawals |
| `src/lib/supabase.js` | ใช้ environment variables |
| `src/services/supabaseClient.js` | ใช้ environment variables |
| `.env.example` | สร้างใหม่ |
| `vercel.json` | สร้างใหม่ |

---

## เมื่อ deploy เสร็จแล้ว

URL จะได้รับประมาณ: `https://th-lotto-xxxxx.vercel.app`

เข้าไปทดสอบ flow หลัก:
1. สมัครสมาชิก
2. Login
3. ดูรายการหวย
4. ทดสอบ Wallet (แสดงยอด)

สำเร็จ! 🎉
