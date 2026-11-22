-- Split Schema
CREATE SCHEMA IF NOT EXISTS split;

-- Groups
CREATE TABLE IF NOT EXISTS split.groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'other',
    default_currency TEXT DEFAULT 'INR',
    simplify_debts BOOLEAN DEFAULT TRUE,
    cover_path TEXT,
    is_friend_ledger BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by UUID REFERENCES auth.users,
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Members
CREATE TABLE IF NOT EXISTS split.group_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID REFERENCES split.groups ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users,
    placeholder_name TEXT,
    role TEXT NOT NULL DEFAULT 'member',
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Expenses
CREATE TABLE IF NOT EXISTS split.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID REFERENCES split.groups ON DELETE CASCADE,
    description TEXT NOT NULL,
    total BIGINT NOT NULL, -- minor units (cents / paise)
    currency TEXT NOT NULL DEFAULT 'INR',
    expense_date DATE NOT NULL DEFAULT CURRENT_DATE,
    category TEXT,
    notes TEXT,
    receipt_path TEXT,
    split_type TEXT NOT NULL DEFAULT 'equal',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by UUID REFERENCES auth.users,
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Expense Payers (supports multiple payers)
CREATE TABLE IF NOT EXISTS split.expense_payers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id UUID REFERENCES split.expenses ON DELETE CASCADE,
    member_id UUID REFERENCES split.group_members ON DELETE CASCADE,
    paid BIGINT NOT NULL -- minor units
);

-- Expense Shares
CREATE TABLE IF NOT EXISTS split.expense_shares (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id UUID REFERENCES split.expenses ON DELETE CASCADE,
    member_id UUID REFERENCES split.group_members ON DELETE CASCADE,
    owed BIGINT NOT NULL, -- minor units
    input_percent NUMERIC(5,2),
    input_shares NUMERIC(8,2),
    input_adjust BIGINT
);

-- Settlements
CREATE TABLE IF NOT EXISTS split.settlements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID REFERENCES split.groups ON DELETE CASCADE,
    from_member UUID REFERENCES split.group_members ON DELETE CASCADE,
    to_member UUID REFERENCES split.group_members ON DELETE CASCADE,
    amount BIGINT NOT NULL,
    currency TEXT NOT NULL DEFAULT 'INR',
    paid_on DATE NOT NULL DEFAULT CURRENT_DATE,
    method TEXT NOT NULL DEFAULT 'cash',
    note TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Friendships
CREATE TABLE IF NOT EXISTS split.friendships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_a UUID REFERENCES auth.users NOT NULL,
    user_b UUID REFERENCES auth.users NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending', -- pending, accepted, blocked
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(user_a, user_b)
);

-- Activity
CREATE TABLE IF NOT EXISTS split.activity (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID REFERENCES split.groups ON DELETE CASCADE,
    actor_id UUID REFERENCES auth.users,
    action TEXT NOT NULL, -- expense_created, settled, etc.
    details JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Comments
CREATE TABLE IF NOT EXISTS split.comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    expense_id UUID REFERENCES split.expenses ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users NOT NULL,
    body TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Enable RLS
ALTER TABLE split.groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.group_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.expense_payers ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.expense_shares ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.settlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.friendships ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE split.comments ENABLE ROW LEVEL SECURITY;

-- Grants
GRANT USAGE ON SCHEMA split TO authenticated, anon;
GRANT ALL ON ALL TABLES IN SCHEMA split TO authenticated;
GRANT SELECT ON ALL TABLES IN SCHEMA split TO anon;
