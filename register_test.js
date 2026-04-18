import { createClient } from '@supabase/supabase-js';

const supabaseUrl = 'https://rSbqIAV6ocOYcoBfGmDk.supabase.co';
const supabaseKey = 'sb_publishable_rSbqIAV6ocOYcoBfGmDk-w_F9bixAVS';
// Note: We might need a service role key for some operations, but we'll try with anon first
const supabase = createClient(supabaseUrl, supabaseKey);

async function registerTestUser() {
    const phoneNumber = '0812345678';
    const pin = '1234';
    const email = `${phoneNumber}@th-lotto.com`;
    const password = pin.padStart(6, '0');

    console.log('Registering test user...');
    const { data: authData, error: authError } = await supabase.auth.signUp({
        email,
        password,
        options: {
            data: {
                phone: phoneNumber,
                full_name: 'สมาชิกระดับพรีเมียม (Test)',
                bank_name: 'กสิกรไทย',
                account_number: '123-4-56789-0'
            }
        }
    });

    if (authError) {
        if (authError.message.includes('already registered')) {
            console.log('User already exists. Attempting login...');
            const { data: loginData, error: loginError } = await supabase.auth.signInWithPassword({
                email,
                password
            });
            if (loginError) throw loginError;
            console.log('Login successful:', loginData.user.id);
            return loginData.user.id;
        }
        throw authError;
    }

    console.log('Registration successful:', authData.user.id);
    return authData.user.id;
}

registerTestUser()
    .then(async () => {
        // Ensure wallet balance is 50,000 for demo
        console.log('Updating wallet balance...');
        // We'll use absolute SQL via our tool later since anon key can't update wallets easily if RLS is strict
    })
    .catch(console.error);
