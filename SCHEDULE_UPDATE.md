# ระบบนับถอยหลัง & วันออกผล - อัพเดท

## ✅ สิ่งที่สร้าง/แก้ไข

### 1. SQL Schema (schema_fix.sql)
เพิ่มคอลัมน์สำหรับระบบวันออกผล:
- `draw_days INTEGER[]` - วันที่ออกผล (เช่น [1,16] สำหรับหวยรัฐบาล)
- `is_daily BOOLEAN` - ออกทุกวันหรือไม่
- `timezone TEXT` - timezone ของหวยนั้นๆ
- `draw_frequency TEXT` - ความถี่ (daily, monthly, 5min)

อัพเดทข้อมูล:
- หวยรัฐบาล: ออกวันที่ 1, 16 (is_daily = false)
- หวยต่างประเทศ: ออกทุกวัน (is_daily = true)
- ยี่กี: ออกทุก 5 นาที

### 2. Library ใหม่ (src/lib/lotterySchedule.js)
ฟังก์ชันหลัก:
- `getLotterySchedule(code)` - ดึง schedule พร้อมคำนวณเวลา
- `getAllLotterySchedules()` - ดึงทั้งหมดพร้อมสถานะ
- `calculateNextDraw(schedule)` - คำนวณเวลาออกผลถัดไป
- `checkIsDrawDay()` - ตรวจสอบวันนี้ออกผลหรือไม่
- `createCountdown()` - ระบบนับถอยหลังแบบ real-time
- `getStatusText()` - ข้อความสถานะภาษาไทย

### 3. แก้ไข LotteryList.jsx
เปลี่ยนการทำงาน:
- ใช้ `getAllLotterySchedules()` แทนการ query โดยตรง
- แสดงสถานะ "เปิดรับแทง/กำลังจะปิด/ปิด/วันนี้ไม่ออก"
- แสดงงวดถัดไปสำหรับหวยที่ไม่ได้ออกทุกวัน
- ปิดการคลิกและ disable ปุ่มถ้าวันนี้ไม่ออกผล
- นับถอยหลังแบบ real-time จากเวลาที่คำนวณแล้ว

## 🎯 ฟีเจอร์ใหม่ที่ได้

| ฟีเจอร์ | รายละเอียด |
|--------|-----------|
| วันนี้ไม่ออก | หวยรัฐบาลแสดง "วันนี้ไม่ออก" ถ้าไม่ใช่วันที่ 1 หรือ 16 |
| งวดถัดไป | แสดงวันที่ออกผลครั้งถัดไป |
| สถานะสี | เขียว=เปิด, เหลือง=กำลังปิด, แดง=ปิด, เทา=ไม่ออก |
| นับถอยหลังถูกต้อง | คำนวณจากวันที่ออกจริง ไม่ใช่แค่เวลา |

## 🚀 วิธีใช้งาน

### รัน SQL อัพเดท:
```sql
-- รันเฉพาะส่วนนี้ใน Supabase SQL Editor
ALTER TABLE public.lottery_schedules 
ADD COLUMN IF NOT EXISTS draw_days INTEGER[] DEFAULT ARRAY[1,2,3,4,5,6,7],
ADD COLUMN IF NOT EXISTS is_daily BOOLEAN DEFAULT true,
ADD COLUMN IF NOT EXISTS timezone TEXT DEFAULT 'Asia/Bangkok',
ADD COLUMN IF NOT EXISTS draw_frequency TEXT DEFAULT 'daily';

-- อัพเดทข้อมูล
UPDATE public.lottery_schedules 
SET draw_days = ARRAY[1, 16], is_daily = false, draw_frequency = 'monthly'
WHERE lottery_type = 'thai';

UPDATE public.lottery_schedules 
SET is_daily = true, draw_frequency = 'daily'
WHERE lottery_type != 'thai';

UPDATE public.lottery_schedules 
SET draw_frequency = '5min'
WHERE lottery_type = 'yeekee';
```

### Deploy:
```bash
vercel --prod
```

## 📊 ตัวอย่างการแสดงผล

**หวยรัฐบาล (วันที่ 1 หรือ 16):**
- เปิดรับแทง + นับถอยหลัง
- วันอื่น: แสดง "วันนี้ไม่ออก" + งวดถัดไป 1 ส.ค.

**ฮานอย VIP (ทุกวัน):**
- เปิดรับแทง + นับถอยหลัง
- ปิด 18:30, ออกผล 19:00

**ยี่กี (ทุก 5 นาที):**
- นับถอยหลังไปรอบถัดไป
- ออกผลตลอด 24 ชม.

---

**พร้อมใช้งาน!** 🎉
