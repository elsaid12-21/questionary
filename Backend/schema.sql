-- ======================================
--  SCHEMAS
-- ======================================
CREATE SCHEMA IF NOT EXISTS app;
CREATE SCHEMA IF NOT EXISTS sr;

-- ======================================
--  USERS (local, not Supabase)
--  If you're using your own auth system locally,
--  this is your user table.
-- ======================================
CREATE TABLE IF NOT EXISTS app.profiles (
    user_id UUID PRIMARY KEY,
    username TEXT UNIQUE NOT NULL,
    display_name TEXT,
    avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- ======================================
--  DECKS
-- ======================================
CREATE TABLE IF NOT EXISTS app.decks (
    deck_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL REFERENCES app.profiles(user_id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- ======================================
--  CARDS
-- ======================================
CREATE TABLE IF NOT EXISTS app.cards (
    card_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    deck_id UUID REFERENCES app.decks(deck_id) ON DELETE CASCADE,
    owner_id UUID NOT NULL REFERENCES app.profiles(user_id) ON DELETE CASCADE,
    content JSONB NOT NULL,   -- { front, back, cloze, hints }
    created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_cards_deck ON app.cards(deck_id);
CREATE INDEX IF NOT EXISTS idx_cards_owner ON app.cards(owner_id);

-- ======================================
--  SPACED REPETITION STATE
--  One row per user per card.
-- ======================================
CREATE TABLE IF NOT EXISTS sr.states (
    state_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES app.profiles(user_id) ON DELETE CASCADE,
    card_id UUID NOT NULL REFERENCES app.cards(card_id) ON DELETE CASCADE,

    repetition INT DEFAULT 0,       -- successful reps in a row
    interval_days INT DEFAULT 0,    -- days until next review
    next_review_at TIMESTAMPTZ DEFAULT now(),
    last_reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now(),
    updated_at TIMESTAMPTZ DEFAULT now(),

    UNIQUE (user_id, card_id)
);

CREATE INDEX IF NOT EXISTS idx_sr_user_next
    ON sr.states(user_id, next_review_at);

-- ======================================
--  REVIEW LOG
-- ======================================
CREATE TABLE IF NOT EXISTS sr.reviews (
    review_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES app.profiles(user_id),
    card_id UUID NOT NULL REFERENCES app.cards(card_id),
    response TEXT NOT NULL,      -- 'forgot' | 'meh' | 'got_it'
    elapsed_ms INT,
    created_at TIMESTAMPTZ DEFAULT now(),
    metadata JSONB DEFAULT '{}'::jsonb
);

CREATE INDEX IF NOT EXISTS idx_reviews_user
    ON sr.reviews(user_id, created_at);

