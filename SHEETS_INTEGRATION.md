# Google Sheets Integration - ระบบดึงผลรางวัลอัตโนมัติ

## 🎯 ภาพรวม

ระบบดึงผลรางวัลจาก **Google Sheets CSV** และแสดงผลบนหน้าเว็บแบบ Real-time พร้อมคำนวณผู้ถูกรางวัลอัตโนมัติ

---

## 📦 ไฟล์ที่สร้างใหม่

| ไฟล์ | รายละเอียด |
|------|----------|
| `src/services/googleSheetApi.js` | API ดึงผลจาก Google Sheets CSV |
| `src/lib/winnerCalculator.js` | คำนวณผู้ถูกรางวัลอัตโนมัติ |
| `api/sync-results.js` | Cron Job endpoint สำหรับ Vercel |
| `src/pages/Results.jsx` (แก้) | แสดงผลจาก Google Sheets |
| `vercel.json` (แก้) | เพิ่ม cron job configuration |
| `schema_fix.sql` (แก้) | เพิ่ม RPC `credit_winners` |

---

## 🔄 วิธีทำงาน

### 1. ดึงผลจาก Google Sheets
```
Google Sheets CSV → googleSheetApi.js → JSON
```

### 2. แสดงผลบนหน้าเว็บ
```
Results.jsx → fetchSheetResults() → แสดงผล
```

### 3. คำนวณผู้ถูกรางวัล
```
ผลจาก Sheets → winnerCalculator.js → checkBetWinner() → อัพเดท bet status
```

### 4. เครดิตเงิน
```
RPC credit_winners() → เพิ่ม balance → บันทึก transaction
```

---

## 🚀 วิธีใช้งาน

### ขั้นที่ 1: รัน SQL อัพเดท

รันส่วนที่เพิ่มใน `schema_fix.sql`:
```sql
-- รันเฉพาะส่วน 8.5 (credit_winners function)
```

### ขั้นที่ 2: ตั้งค่า Environment Variables

ใน Vercel:
```
CRON_SECRET = your-random-secret-key
```

ใน `.env`:
```env
VITE_SUPABASE_URL=your-supabase-url
VITE_SUPABASE_ANON_KEY=your-anon-key
```

### ขั้นที่ 3: Deploy บน Vercel

```bash
vercel --prod
```

### ขั้นที่ 4: Cron Job ทำงานอัตโนมัติ

Vercel จะรัน `/api/sync-results` ทุก 5 นาที:
- ดึงผลล่าสุดจาก Google Sheets
- คำนวณผู้ถูกรางวัล
- เครดิตเงินให้ผู้ถูก
- บันทึกผลลง Supabase

---

## 📊 โครงสร้างข้อมูลใน Google Sheets

คอลัมน์ที่ควรมีใน Sheet:

| คอลัมน์ | ตัวอย่าง | รายละเอียด |
|---------|----------|----------|
| วันที่ | 18/04/2567 | วันที่ออกผล |
| หวยรัฐบาล_3ตัวบน | 123 | ผล 3 ตัวบน |
| หวยรัฐบาล_2ตัวล่าง | 45 | ผล 2 ตัวล่าง |
| หวยรัฐบาล_3ตัวหน้า | 456 | ผล 3 ตัวหน้า |
| ฮานอย_3ตัวบน | 789 | ผลฮานอย |
| ฮานอย_2ตัวล่าง | 12 | ผลฮานอย 2 ตัว |
| ลาว_3ตัวบน | 345 | ผลลาว |
| ลาว_2ตัวล่าง | 67 | ผลลาว 2 ตัว |
| มาเลย์_3ตัวบน | 901 | ผลมาเลย์ |

---

## 🧪 ทดสอบระบบ

### ทดสอบดึงผลจาก Sheets
```javascript
import { getLatestResult } from './services/googleSheetApi';

const result = await getLatestResult();
console.log(result); // { draw_date, thai_gov_3top, ... }
```

### ทดสอบคำนวณผู้ถูกรางวัล
```javascript
import { calculateWinners } from './lib/winnerCalculator';

const result = {
  draw_date: '2024-04-18',
  thai_gov_3top: '123',
  thai_gov_2bottom: '45'
};

const stats = await calculateWinners(result);
console.log(stats); // { processed: 100, winners: 5, totalPayout: 5000 }
```

### ทดสอบ Cron Job ด้วย curl
```bash
curl -X POST https://your-app.vercel.app/api/sync-results \
  -H "Authorization: Bearer your-secret-key"
```

---

## 🔧 แก้ไขปัญหาที่พบบ่อย

### ปัญหา: Google Sheets ดึงไม่ได้
- ตรวจสอบว่า Sheet เป็น Public
- ตรวจสอบลิงก์ CSV ถูกต้อง
- เปิด Console ดู error

### ปัญหา: ผลไม่แสดง
- ตรวจสอบว่าชื่อคอลัมน์ตรงกับใน `googleSheetApi.js`
- เปลี่ยนชื่อคอลัมน์ใน code ให้ตรงกับ Sheet

### ปัญหา: Cron Job ไม่ทำงาน
- ตรวจสอบ `CRON_SECRET` ใน Vercel
- ตรวจสอบว่า `vercel.json` อัพเดทแล้ว

---

## ✅ ตรวจสอบรายการ

- [ ] รัน SQL ใน Supabase
- [ ] ตั้งค่า Environment Variables
- [ ] Deploy บน Vercel
- [ ] ทดสอบหน้า Results
- [ ] ทดสอบ Cron Job
- [ ] ตรวจสอบการคำนวณผู้ถูกรางวัล

---

**ระบบพร้อมใช้งาน!** 🎉
