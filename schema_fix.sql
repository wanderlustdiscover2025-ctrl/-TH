-- =====================================================
-- TH-LOTTO SCHEMA FIX - แก้ไขปัญหาที่พบจากการตรวจสอบ
-- รัน Script นี้ใน Supabase Dashboard > SQL Editor
-- =====================================================

-- =====================================================
-- 1. เพิ่มคอลัมน์ที่ขาดใน profiles
-- =====================================================
ALTER TABLE public.profiles 
ADD COLUMN IF NOT EXISTS display_name TEXT,
ADD COLUMN IF NOT EXISTS referral_code TEXT UNIQUE,
ADD COLUMN IF NOT EXISTS referred_by UUID REFERENCES public.profiles(id),
ADD COLUMN IF NOT EXISTS vip_tier INTEGER DEFAULT 1,
ADD COLUMN IF NOT EXISTS role TEXT DEFAULT 'member';

-- สร้ง referral_code อัตโนมัติสำหรับ user ที่มีอยู่
UPDATE public.profiles 
SET referral_code = 'THP' || upper(substr(md5(random()::text), 0, 8))
WHERE referral_code IS NULL;

-- =====================================================
-- 2. เพิ่มคอลัมน์ที่ขาดใน wallets
-- =====================================================
ALTER TABLE public.wallets 
ADD COLUMN IF NOT EXISTS turnover_required DECIMAL(15, 2) DEFAULT 0.00,
ADD COLUMN IF NOT EXISTS withdraw_quota_used INTEGER DEFAULT 0,
ADD COLUMN IF NOT EXISTS last_quota_reset TIMESTAMPTZ DEFAULT NOW();

-- =====================================================
-- 3. เพิ่มคอลัมน์ที่ขาดใน bets
-- =====================================================
ALTER TABLE public.bets 
ADD COLUMN IF NOT EXISTS win_amount DECIMAL(15, 2) DEFAULT 0.00,
ADD COLUMN IF NOT EXISTS lottery_code TEXT;

-- =====================================================
-- 4. สร้างตาราง lottery_schedules (ขาด)
-- =====================================================
CREATE TABLE IF NOT EXISTS public.lottery_schedules (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  lottery_type TEXT NOT NULL,
  lottery_code TEXT,
  close_time TIME NOT NULL,
  result_time TIME,
  is_active BOOLEAN DEFAULT true,
  display_order INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Seed data สำหรับ lottery_schedules
INSERT INTO public.lottery_schedules (lottery_type, lottery_code, close_time, result_time, display_order) VALUES
  ('thai', 'TH_GOV', '15:20:00', '16:00:00', 1),
  ('hanoi', 'HANOI_VIP', '18:30:00', '19:00:00', 2),
  ('lao', 'LAO_DEV', '20:30:00', '21:00:00', 3),
  ('malay', 'MALAY', '19:00:00', '19:30:00', 4),
  ('yeekee', 'YEEKEE', '23:55:00', '00:00:00', 5),
  ('hanoi_normal', 'HANOI', '18:00:00', '18:30:00', 6),
  ('hanoi_special', 'HANOI_SPECIAL', '19:00:00', '19:30:00', 7)
ON CONFLICT DO NOTHING;

-- =====================================================
-- 5. สร้างตาราง payment_channels (ขาด)
-- =====================================================
CREATE TABLE IF NOT EXISTS public.payment_channels (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT NOT NULL,
  type TEXT DEFAULT 'bank', -- 'bank', 'qr', 'wallet'
  bank_code TEXT,
  account_number TEXT,
  account_name TEXT,
  image_url TEXT,
  is_active BOOLEAN DEFAULT true,
  display_order INTEGER DEFAULT 0,
  min_deposit DECIMAL(15, 2) DEFAULT 100.00,
  max_deposit DECIMAL(15, 2) DEFAULT 100000.00,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Seed data สำหรับ payment_channels
INSERT INTO public.payment_channels (name, type, bank_code, account_name, is_active, display_order) VALUES
  ('QR Code PromptPay', 'qr', 'PROMPTPAY', 'TH-LOTTO Official', true, 1),
  ('ธนาคารกสิกรไทย', 'bank', 'KBANK', 'TH-LOTTO Co., Ltd.', true, 2),
  ('ธนาคารไทยพาณิชย์', 'bank', 'SCB', 'TH-LOTTO Co., Ltd.', true, 3),
  ('ธนาคารกรุงไทย', 'bank', 'KTB', 'TH-LOTTO Co., Ltd.', true, 4),
  ('ทรูมันนี่วอลเล็ท', 'wallet', 'TRUEWALLET', 'TH-LOTTO', true, 5)
ON CONFLICT DO NOTHING;

-- =====================================================
-- 6. สร้างตาราง user_points (ขาด)
-- =====================================================
CREATE TABLE IF NOT EXISTS public.user_points (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  points INTEGER DEFAULT 0,
  total_earned INTEGER DEFAULT 0,
  total_redeemed INTEGER DEFAULT 0,
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id)
);

-- =====================================================
-- 7. สร้าง RLS Policies สำหรับตารางใหม่
-- =====================================================
ALTER TABLE public.lottery_schedules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_points ENABLE ROW LEVEL SECURITY;

-- Public read access
CREATE POLICY IF NOT EXISTS "Public read lottery_schedules" 
ON public.lottery_schedules FOR SELECT TO anon, authenticated USING (true);

CREATE POLICY IF NOT EXISTS "Public read payment_channels" 
ON public.payment_channels FOR SELECT TO anon, authenticated USING (true);

CREATE POLICY IF NOT EXISTS "User own points" 
ON public.user_points FOR ALL TO authenticated USING (auth.uid() = user_id);

GRANT SELECT ON public.lottery_schedules TO anon, authenticated;
GRANT SELECT ON public.payment_channels TO anon, authenticated;
GRANT ALL ON public.user_points TO authenticated;

-- =====================================================
-- 8. สร้าง RPC Functions
-- =====================================================

-- 8.1 fn_place_bet - สำหรับแทงหวย
CREATE OR REPLACE FUNCTION public.fn_place_bet(
  p_user_id UUID,
  p_lottery_code TEXT,
  p_draw_date DATE,
  p_bet_type TEXT,
  p_numbers TEXT,
  p_amount DECIMAL
) RETURNS JSONB AS $$
DECLARE
  v_wallet RECORD;
  v_payout_rate DECIMAL;
  v_bet_id UUID;
BEGIN
  -- ตรวจสอบ wallet
  SELECT * INTO v_wallet FROM public.wallets WHERE user_id = p_user_id FOR UPDATE;
  
  IF v_wallet.balance < p_amount THEN
    RETURN jsonb_build_object('success', false, 'error', 'ยอดเงินไม่เพียงพอ');
  END IF;
  
  -- หาอัตราจ่าย
  SELECT rate INTO v_payout_rate FROM public.payout_rates 
  WHERE market = (SELECT type FROM public.lottery_markets WHERE name LIKE '%' || p_lottery_code || '%' LIMIT 1)
  AND bet_type = p_bet_type
  LIMIT 1;
  
  IF v_payout_rate IS NULL THEN
    v_payout_rate := 90; -- default
  END IF;
  
  -- หักเงิน
  UPDATE public.wallets 
  SET balance = balance - p_amount, 
      total_bets = total_bets + p_amount,
      updated_at = NOW()
  WHERE user_id = p_user_id;
  
  -- สร้าง bet
  INSERT INTO public.bets (user_id, lottery_code, draw_date, bet_type, numbers, amount, payout_rate, status)
  VALUES (p_user_id, p_lottery_code, p_draw_date, p_bet_type, p_numbers, p_amount, v_payout_rate, 'pending')
  RETURNING id INTO v_bet_id;
  
  -- บันทึก transaction
  INSERT INTO public.transactions (user_id, type, amount, status, reference_id, note)
  VALUES (p_user_id, 'bet', p_amount, 'completed', v_bet_id::TEXT, 'แทงหวย ' || p_lottery_code);
  
  RETURN jsonb_build_object('success', true, 'bet_id', v_bet_id);
EXCEPTION WHEN OTHERS THEN
  RETURN jsonb_build_object('success', false, 'error', SQLERRM);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 8.2 generate_internal_otp - สร้าง OTP
CREATE OR REPLACE FUNCTION public.generate_internal_otp(
  p_phone TEXT
) RETURNS TEXT AS $$
DECLARE
  v_otp TEXT;
  v_expires TIMESTAMPTZ;
BEGIN
  v_otp := lpad(floor(random() * 1000000)::TEXT, 6, '0');
  v_expires := NOW() + INTERVAL '5 minutes';
  
  -- เก็บใน temporary storage (ใช้ table หรือใน production ใช้ Redis)
  -- ที่นี่สร้าง table สำหรับเก็บ OTP
  INSERT INTO public.otp_codes (phone, code, expires_at, used)
  VALUES (p_phone, v_otp, v_expires, false)
  ON CONFLICT (phone) DO UPDATE SET 
    code = v_otp, 
    expires_at = v_expires, 
    used = false,
    created_at = NOW();
  
  RETURN v_otp;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 8.3 verify_internal_otp - ยืนยัน OTP
CREATE OR REPLACE FUNCTION public.verify_internal_otp(
  p_phone TEXT,
  p_code TEXT
) RETURNS BOOLEAN AS $$
DECLARE
  v_record RECORD;
BEGIN
  SELECT * INTO v_record FROM public.otp_codes 
  WHERE phone = p_phone AND code = p_code AND used = false AND expires_at > NOW();
  
  IF v_record.id IS NULL THEN
    RETURN false;
  END IF;
  
  UPDATE public.otp_codes SET used = true WHERE id = v_record.id;
  RETURN true;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 8.4 get_lottery_trading_status - สถานะการแทง
CREATE OR REPLACE FUNCTION public.get_lottery_trading_status(
  l_code TEXT
) RETURNS TABLE (
  is_open BOOLEAN,
  close_time TEXT,
  time_remaining INTEGER
) AS $$
DECLARE
  v_close TIME;
  v_now TIME;
  v_diff INTEGER;
BEGIN
  SELECT ls.close_time INTO v_close 
  FROM public.lottery_schedules ls 
  WHERE ls.lottery_code = l_code OR ls.lottery_type = l_code
  LIMIT 1;
  
  IF v_close IS NULL THEN
    v_close := '15:20:00'::TIME;
  END IF;
  
  v_now := NOW()::TIME;
  v_diff := EXTRACT(EPOCH FROM (v_close - v_now))::INTEGER;
  
  IF v_diff < 0 THEN
    v_diff := 0;
  END IF;
  
  RETURN QUERY SELECT v_close > v_now, v_close::TEXT, v_diff;
END;
$$ LANGUAGE plpgsql STABLE SECURITY DEFINER;

-- 8.5 credit_winners - เครดิตเงินให้ผู้ถูกรางวัล
CREATE OR REPLACE FUNCTION public.credit_winners(
  p_bet_id UUID,
  p_amount DECIMAL
) RETURNS JSONB AS $$
DECLARE
  v_bet RECORD;
  v_user_id UUID;
BEGIN
  -- ดึงข้อมูล bet
  SELECT * INTO v_bet FROM public.bets WHERE id = p_bet_id;
  
  IF v_bet.id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'Bet not found');
  END IF;
  
  v_user_id := v_bet.user_id;
  
  -- เพิ่มเงินใน wallet
  UPDATE public.wallets 
  SET balance = balance + p_amount,
      total_won = total_won + p_amount,
      updated_at = NOW()
  WHERE user_id = v_user_id;
  
  -- บันทึก transaction
  INSERT INTO public.transactions (user_id, type, amount, status, reference_id, note, details)
  VALUES (
    v_user_id, 
    'win', 
    p_amount, 
    'completed', 
    v_bet_id::TEXT, 
    'ถูกรางวัล', 
    jsonb_build_object('bet_id', v_bet_id, 'payout_amount', p_amount)
  );
  
  -- อัพเดท bet ว่าจ่ายแล้ว
  UPDATE public.bets 
  SET is_paid = true, 
      updated_at = NOW()
  WHERE id = p_bet_id;
  
  RETURN jsonb_build_object('success', true, 'amount', p_amount, 'user_id', v_user_id);
EXCEPTION WHEN OTHERS THEN
  RETURN jsonb_build_object('success', false, 'error', SQLERRM);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =====================================================
-- 8.5 เพิ่มคอลัมน์สำหรับระบบนับถอยหลัง (วันออกผล)
-- =====================================================
ALTER TABLE public.lottery_schedules 
ADD COLUMN IF NOT EXISTS draw_days INTEGER[] DEFAULT ARRAY[1,2,3,4,5,6,7],
ADD COLUMN IF NOT EXISTS is_daily BOOLEAN DEFAULT true,
ADD COLUMN IF NOT EXISTS timezone TEXT DEFAULT 'Asia/Bangkok',
ADD COLUMN IF NOT EXISTS draw_frequency TEXT DEFAULT 'daily'; -- 'daily', 'weekly', 'monthly', 'custom'

-- อัพเดทข้อมูลหวยรัฐบาล (ออกแค่ 2 วัน/เดือน)
UPDATE public.lottery_schedules 
SET draw_days = ARRAY[1, 16], 
    is_daily = false,
    draw_frequency = 'monthly'
WHERE lottery_type = 'thai' OR lottery_code = 'TH_GOV';

-- อัพเดทข้อมูลหวยต่างประเทศ
UPDATE public.lottery_schedules 
SET is_daily = true,
    draw_frequency = 'daily'
WHERE lottery_type != 'thai';

-- อัพเดทยี่กี (ออกทุก 5 นาที)
UPDATE public.lottery_schedules 
SET draw_frequency = '5min',
    close_time = '23:55:00'
WHERE lottery_type = 'yeekee';

-- =====================================================
-- 9. สร้างตารางสำหรับเก็บ OTP (ถ้าไม่มี)
-- =====================================================
CREATE TABLE IF NOT EXISTS public.otp_codes (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  phone TEXT NOT NULL,
  code TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  used BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(phone)
);

ALTER TABLE public.otp_codes ENABLE ROW LEVEL SECURITY;
CREATE POLICY IF NOT EXISTS "Service role manage otp" 
ON public.otp_codes FOR ALL TO service_role USING (true);

-- =====================================================
-- 10. แก้ไข index เพื่อ performance
-- =====================================================
CREATE INDEX IF NOT EXISTS idx_bets_user_id ON public.bets(user_id);
CREATE INDEX IF NOT EXISTS idx_bets_status ON public.bets(status);
CREATE INDEX IF NOT EXISTS idx_bets_created_at ON public.bets(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON public.transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_lottery_schedules_type ON public.lottery_schedules(lottery_type);

-- ✅ DONE: รัน SQL นี้เพื่อแก้ไขปัญหาทั้งหมด
