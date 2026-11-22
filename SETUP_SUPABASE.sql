-- ==============================================================================
-- HISAABTRACKERR MASTER SUPABASE SQL SCHEMA SETUP
-- Run this script in your Supabase Dashboard: SQL Editor -> New Query -> Run
-- ==============================================================================

-- 1. PROFILES TABLE (linked to auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    username TEXT UNIQUE,
    display_name TEXT,
    avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Auto-create profile on signup trigger
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, username, display_name)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'username', split_part(NEW.email, '@', 1)),
        COALESCE(NEW.raw_user_meta_data->>'display_name', split_part(NEW.email, '@', 1))
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT OR UPDATE ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 2. SPLIT GROUPS
CREATE TABLE IF NOT EXISTS public.split_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'other',
    default_currency TEXT NOT NULL DEFAULT 'INR',
    simplify_debts BOOLEAN NOT NULL DEFAULT TRUE,
    invite_code TEXT UNIQUE NOT NULL DEFAULT substring(md5(random()::text) from 1 for 8),
    cover_path TEXT,
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

-- 3. SPLIT GROUP MEMBERS
CREATE TABLE IF NOT EXISTS public.split_group_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID NOT NULL REFERENCES public.split_groups(id) ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    placeholder_name TEXT,
    role TEXT NOT NULL DEFAULT 'member',
    invited_email TEXT,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. SPLIT EXPENSES
CREATE TABLE IF NOT EXISTS public.split_expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID NOT NULL REFERENCES public.split_groups(id) ON DELETE CASCADE,
    description TEXT NOT NULL,
    amount BIGINT NOT NULL, -- minor units (cents / paise)
    currency TEXT NOT NULL DEFAULT 'INR',
    expense_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    category TEXT DEFAULT 'General',
    notes TEXT,
    receipt_path TEXT,
    split_type TEXT NOT NULL DEFAULT 'equal',
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ
);

-- 5. SPLIT EXPENSE PAYERS
CREATE TABLE IF NOT EXISTS public.split_expense_payers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id UUID NOT NULL REFERENCES public.split_expenses(id) ON DELETE CASCADE,
    member_id UUID NOT NULL REFERENCES public.split_group_members(id) ON DELETE CASCADE,
    amount BIGINT NOT NULL,
    paid BIGINT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 6. SPLIT EXPENSE SHARES
CREATE TABLE IF NOT EXISTS public.split_expense_shares (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id UUID NOT NULL REFERENCES public.split_expenses(id) ON DELETE CASCADE,
    member_id UUID NOT NULL REFERENCES public.split_group_members(id) ON DELETE CASCADE,
    amount BIGINT NOT NULL,
    owed BIGINT,
    input_percent NUMERIC(5,2),
    input_shares NUMERIC(8,2),
    input_adjust BIGINT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 7. SPLIT SETTLEMENTS
CREATE TABLE IF NOT EXISTS public.split_settlements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID NOT NULL REFERENCES public.split_groups(id) ON DELETE CASCADE,
    from_member UUID NOT NULL REFERENCES public.split_group_members(id) ON DELETE CASCADE,
    to_member UUID NOT NULL REFERENCES public.split_group_members(id) ON DELETE CASCADE,
    amount BIGINT NOT NULL,
    currency TEXT NOT NULL DEFAULT 'INR',
    paid_on TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    payment_method TEXT NOT NULL DEFAULT 'UPI / Cash',
    notes TEXT,
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. SPLIT FRIENDS
CREATE TABLE IF NOT EXISTS public.split_friends (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    friend_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    friend_name TEXT NOT NULL,
    contact_info TEXT,
    status TEXT NOT NULL DEFAULT 'accepted',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. SPLIT ACTIVITY
CREATE TABLE IF NOT EXISTS public.split_activity (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID REFERENCES public.split_groups(id) ON DELETE CASCADE,
    actor_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    action TEXT NOT NULL,
    details JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. SPLIT COMMENTS
CREATE TABLE IF NOT EXISTS public.split_expense_comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id UUID NOT NULL REFERENCES public.split_expenses(id) ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    body TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 11. NOTIFICATIONS
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    module TEXT NOT NULL DEFAULT 'split',
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    data JSONB DEFAULT '{}'::jsonb,
    route TEXT,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 12. SPLIT EMAIL QUEUE & LOGS (Automatic background delivery)
CREATE TABLE IF NOT EXISTS public.split_email_queue (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    to_email TEXT NOT NULL,
    recipient_name TEXT,
    subject TEXT NOT NULL,
    body_html TEXT NOT NULL,
    body_text TEXT,
    event_type TEXT NOT NULL DEFAULT 'general',
    status TEXT NOT NULL DEFAULT 'sent',
    sent_at TIMESTAMPTZ DEFAULT NOW(),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 12. PARTY MODULE TABLES
CREATE TABLE IF NOT EXISTS public.party_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    slot INT,
    role TEXT NOT NULL DEFAULT 'member',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_ipos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'mainboard',
    listing_date TIMESTAMPTZ,
    expected_allotment_date TIMESTAMPTZ,
    status TEXT NOT NULL DEFAULT 'open',
    profit BIGINT,
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ipo_id UUID NOT NULL REFERENCES public.party_ipos(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    user_slot INT DEFAULT 1,
    user_name TEXT,
    status TEXT NOT NULL DEFAULT 'awaiting',
    allotment_count INT DEFAULT 0,
    profit BIGINT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_obligations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    from_user TEXT NOT NULL,
    to_user TEXT NOT NULL,
    amount BIGINT NOT NULL,
    kind TEXT NOT NULL DEFAULT 'ipo',
    entity_id TEXT,
    status TEXT NOT NULL DEFAULT 'pending',
    given_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_obligation_claims (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    obligation_id UUID NOT NULL REFERENCES public.party_obligations(id) ON DELETE CASCADE,
    claimed_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'active',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_obligation_approvals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    claim_id UUID NOT NULL REFERENCES public.party_obligation_claims(id) ON DELETE CASCADE,
    approved_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_persons (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    birth_day INT NOT NULL,
    birth_month INT NOT NULL,
    birth_year INT,
    owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    owner_slot INT DEFAULT 1,
    status TEXT NOT NULL DEFAULT 'pending',
    proof_strength TEXT DEFAULT 'weak',
    proofs JSONB DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_person_votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    person_id UUID NOT NULL REFERENCES public.party_persons(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    vote TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(person_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.party_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mainboard_amount BIGINT NOT NULL DEFAULT 5000,
    sme_threshold BIGINT NOT NULL DEFAULT 100000,
    sme_amount_below BIGINT NOT NULL DEFAULT 5000,
    sme_amount_above BIGINT NOT NULL DEFAULT 10000,
    birthday_amount BIGINT NOT NULL DEFAULT 10000,
    special_party_amount BIGINT NOT NULL DEFAULT 20000,
    reason TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.party_audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    action TEXT NOT NULL,
    details TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ==============================================================================
-- ENABLE ROW LEVEL SECURITY & OPEN POLICIES FOR AUTHENTICATED & ANON USERS
-- ==============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_group_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_expense_payers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_expense_shares ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_settlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_friends ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.split_expense_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_ipos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_obligations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_obligation_claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_obligation_approvals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_persons ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_person_votes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.party_audit_logs ENABLE ROW LEVEL SECURITY;

-- Permissive policies for authenticated and anon users
DO $$
DECLARE
    t TEXT;
BEGIN
    FOR t IN 
        SELECT table_name 
        FROM information_schema.tables 
        WHERE table_schema = 'public' 
          AND table_type = 'BASE TABLE'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS "auth_all_%I" ON public.%I', t, t);
        EXECUTE format('CREATE POLICY "auth_all_%I" ON public.%I FOR ALL TO authenticated USING (true) WITH CHECK (true)', t, t);
        
        EXECUTE format('DROP POLICY IF EXISTS "anon_all_%I" ON public.%I', t, t);
        EXECUTE format('CREATE POLICY "anon_all_%I" ON public.%I FOR ALL TO anon USING (true) WITH CHECK (true)', t, t);
    END LOOP;
END;
$$;

-- Permissions
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL ROUTINES IN SCHEMA public TO anon, authenticated;

-- Enable Supabase Realtime for instant updates (safe idempotent)
DO $$
BEGIN
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.split_groups;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.split_group_members;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.split_expenses;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.split_settlements;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.split_email_queue;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
END;
$$;
