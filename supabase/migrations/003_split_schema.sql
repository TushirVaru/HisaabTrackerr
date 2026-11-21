-- Split Schema
CREATE SCHEMA IF NOT EXISTS split;

-- Groups
CREATE TABLE IF NOT EXISTS split.groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    type TEXT NOT NULL,
    currency TEXT DEFAULT 'INR',
    simplify_debts BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by UUID REFERENCES auth.users NOT NULL
);

-- Members
CREATE TABLE IF NOT EXISTS split.group_members (
    group_id UUID REFERENCES split.groups ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users,
    display_name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'member',
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    PRIMARY KEY (group_id, user_id)
);

-- Expenses
CREATE TABLE IF NOT EXISTS split.expenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id UUID REFERENCES split.groups ON DELETE CASCADE,
    description TEXT NOT NULL,
    total BIGINT NOT NULL, -- minor units
    currency TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by UUID REFERENCES auth.users NOT NULL,
    deleted_at TIMESTAMP WITH TIME ZONE
);

-- Expense Payers (supports multiple)
CREATE TABLE IF NOT EXISTS split.expense_payers (
    expense_id UUID REFERENCES split.expenses ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users NOT NULL,
    paid_amount BIGINT NOT NULL, -- minor units
    PRIMARY KEY (expense_id, user_id)
);

-- Expense Shares
CREATE TABLE IF NOT EXISTS split.expense_shares (
    expense_id UUID REFERENCES split.expenses ON DELETE CASCADE,
    user_id UUID REFERENCES auth.users NOT NULL,
    owed_amount BIGINT NOT NULL, -- minor units
    PRIMARY KEY (expense_id, user_id)
);
