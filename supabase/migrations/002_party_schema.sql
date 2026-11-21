-- Party Schema - Complete Migration
-- This replaces the previous party schema migration

-- Create party schema
CREATE SCHEMA IF NOT EXISTS party;

-- Party Members table (3 fixed friends + 1 admin)
CREATE TABLE party.members (
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
    slot INTEGER, -- 1, 2, 3 for members, NULL for admin
    role TEXT NOT NULL CHECK (role IN ('member', 'admin')),
    display_name TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Enable RLS
ALTER TABLE party.members ENABLE ROW LEVEL SECURITY;

-- Only party members can view members
CREATE POLICY "Party members can view members"
    ON party.members FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

-- Persons (birthday entries)
CREATE TABLE party.persons (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_slot INTEGER NOT NULL CHECK (owner_slot BETWEEN 1 AND 3),
    name TEXT NOT NULL,
    day INTEGER NOT NULL CHECK (day BETWEEN 1 AND 31),
    month INTEGER NOT NULL CHECK (month BETWEEN 1 AND 12),
    year INTEGER,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    proof_strength TEXT CHECK (proof_strength IN ('none', 'weak', 'strong')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(owner_slot, name)
);

ALTER TABLE party.persons ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view all persons"
    ON party.persons FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Members can insert their own persons"
    ON party.persons FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM party.members
            WHERE user_id = auth.uid() AND slot = owner_slot
        )
    );

CREATE POLICY "Members can update their own persons"
    ON party.persons FOR UPDATE
    USING (
        EXISTS (
            SELECT 1 FROM party.members
            WHERE user_id = auth.uid() AND slot = owner_slot
        )
    );

-- Proofs for birthday entries
CREATE TABLE party.proofs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    person_id UUID REFERENCES party.persons(id) ON DELETE CASCADE NOT NULL,
    kind TEXT NOT NULL CHECK (kind IN ('text', 'image', 'document')),
    content TEXT NOT NULL, -- text content or file URL
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE party.proofs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view proofs"
    ON party.proofs FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Members can insert proofs for their persons"
    ON party.proofs FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM party.persons p
            JOIN party.members m ON p.owner_slot = m.slot
            WHERE p.id = person_id AND m.user_id = auth.uid()
        )
    );

-- Votes on birthday entries
CREATE TABLE party.votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    person_id UUID REFERENCES party.persons(id) ON DELETE CASCADE NOT NULL,
    voter_slot INTEGER NOT NULL CHECK (voter_slot BETWEEN 1 AND 3),
    vote TEXT NOT NULL CHECK (vote IN ('yes', 'no')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(person_id, voter_slot)
);

ALTER TABLE party.votes ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view votes"
    ON party.votes FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Members can insert their own votes"
    ON party.votes FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM party.members
            WHERE user_id = auth.uid() AND slot = voter_slot
        )
    );

-- IPOs table
CREATE TABLE party.ipos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('mainboard', 'sme')),
    listing_date DATE NOT NULL,
    is_settled BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE party.ipos ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view IPOs"
    ON party.ipos FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Admin can manage IPOs"
    ON party.ipos FOR ALL
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid() AND role = 'admin'));

-- IPO Applications
CREATE TABLE party.applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ipo_id UUID REFERENCES party.ipos(id) ON DELETE CASCADE NOT NULL,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    status TEXT NOT NULL DEFAULT 'applied' CHECK (status IN ('applied', 'allotted', 'not_allotted')),
    allotment_count INTEGER DEFAULT 0,
    profit INTEGER DEFAULT 0, -- in paise
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(ipo_id, user_id)
);

ALTER TABLE party.applications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view applications"
    ON party.applications FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Members can insert their own applications"
    ON party.applications FOR INSERT
    WITH CHECK (user_id = auth.uid());

CREATE POLICY "Admin can update applications"
    ON party.applications FOR UPDATE
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid() AND role = 'admin'));

-- Obligations (party debts)
CREATE TABLE party.obligations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    from_user UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    to_user UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    kind TEXT NOT NULL CHECK (kind IN ('ipo', 'birthday', 'special')),
    amount INTEGER NOT NULL, -- in paise
    reference_id UUID, -- IPO id or person id
    year INTEGER NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'claimed', 'approved', 'cancelled')),
    claimed_at TIMESTAMPTZ,
    approved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE party.obligations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view obligations"
    ON party.obligations FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Receivers can claim obligations"
    ON party.obligations FOR UPDATE
    USING (to_user = auth.uid() OR from_user = auth.uid());

-- Rules configuration
CREATE TABLE party.rules_config (
    id INTEGER PRIMARY KEY DEFAULT 1,
    mainboard_amount INTEGER NOT NULL, -- in paise
    sme_threshold INTEGER NOT NULL, -- in paise
    sme_amount_below INTEGER NOT NULL, -- in paise
    sme_amount_above INTEGER NOT NULL, -- in paise
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    CHECK (id = 1) -- Only one row allowed
);

ALTER TABLE party.rules_config ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Members can view rules"
    ON party.rules_config FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid()));

CREATE POLICY "Admin can update rules"
    ON party.rules_config FOR UPDATE
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid() AND role = 'admin'));

-- Insert default rules (amounts in paise: ₹500 = 50000 paise)
INSERT INTO party.rules_config (mainboard_amount, sme_threshold, sme_amount_below, sme_amount_above)
VALUES (50000, 1000000, 25000, 50000)
ON CONFLICT (id) DO NOTHING;

-- Audit logs
CREATE TABLE party.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    action TEXT NOT NULL,
    entity_type TEXT NOT NULL,
    entity_id UUID,
    details JSONB,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE party.audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admin can view audit logs"
    ON party.audit_logs FOR SELECT
    USING (EXISTS (SELECT 1 FROM party.members WHERE user_id = auth.uid() AND role = 'admin'));

-- Indexes
CREATE INDEX idx_persons_status ON party.persons(status);
CREATE INDEX idx_persons_owner ON party.persons(owner_slot);
CREATE INDEX idx_obligations_from ON party.obligations(from_user);
CREATE INDEX idx_obligations_to ON party.obligations(to_user);
CREATE INDEX idx_obligations_status ON party.obligations(status);
CREATE INDEX idx_applications_ipo ON party.applications(ipo_id);
CREATE INDEX idx_applications_user ON party.applications(user_id);