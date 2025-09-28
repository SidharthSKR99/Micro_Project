-- =============================================
-- ECONOMY SCHEMA: Wallets, Bets & Transactions
-- =============================================

-- User wallets
CREATE TABLE IF NOT EXISTS user_wallets (
    id SERIAL PRIMARY KEY,
    user_id INTEGER UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    balance DECIMAL(15,2) DEFAULT 0.00,
    total_earned DECIMAL(15,2) DEFAULT 0.00,
    total_spent DECIMAL(15,2) DEFAULT 0.00,
    total_bet DECIMAL(15,2) DEFAULT 0.00,
    total_won DECIMAL(15,2) DEFAULT 0.00,
    frozen_balance DECIMAL(15,2) DEFAULT 0.00, -- Balance locked in active bets
    currency VARCHAR(10) DEFAULT 'USD',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Transaction types enum
CREATE TYPE transaction_type AS ENUM (
    'deposit', 'withdrawal', 'match_entry', 'match_prize', 
    'bet_placed', 'bet_won', 'bet_lost', 'bet_refund',
    'admin_credit', 'admin_debit', 'referral_bonus'
);

-- Transaction statuses enum
CREATE TYPE transaction_status AS ENUM ('pending', 'completed', 'failed', 'cancelled', 'refunded');

-- All financial transactions
CREATE TABLE IF NOT EXISTS transactions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    type transaction_type NOT NULL,
    status transaction_status DEFAULT 'pending',
    amount DECIMAL(15,2) NOT NULL,
    balance_before DECIMAL(15,2) NOT NULL,
    balance_after DECIMAL(15,2),
    reference_type VARCHAR(50), -- match, bet, deposit, etc.
    reference_id INTEGER, -- ID of the referenced entity
    description TEXT,
    metadata JSONB DEFAULT '{}',
    processed_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Betting system
CREATE TYPE bet_type AS ENUM ('winner', 'score_over_under', 'first_to_solve', 'completion_time', 'custom');
CREATE TYPE bet_status AS ENUM ('active', 'won', 'lost', 'cancelled', 'refunded');

-- Betting markets for matches
CREATE TABLE IF NOT EXISTS betting_markets (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    market_type bet_type NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    odds JSONB NOT NULL, -- Dynamic odds for different outcomes
    total_volume DECIMAL(15,2) DEFAULT 0.00,
    is_active BOOLEAN DEFAULT TRUE,
    closes_at TIMESTAMP, -- When betting closes
    settled_at TIMESTAMP, -- When market is settled
    winning_outcome VARCHAR(100), -- The actual result
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Individual bets placed by users
CREATE TABLE IF NOT EXISTS user_bets (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    market_id INTEGER REFERENCES betting_markets(id) ON DELETE CASCADE,
    amount DECIMAL(15,2) NOT NULL,
    odds DECIMAL(8,2) NOT NULL, -- Odds at time of bet
    predicted_outcome VARCHAR(100) NOT NULL,
    potential_payout DECIMAL(15,2) NOT NULL,
    actual_payout DECIMAL(15,2) DEFAULT 0.00,
    status bet_status DEFAULT 'active',
    placed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    settled_at TIMESTAMP
);

-- Deposits and withdrawals
CREATE TABLE IF NOT EXISTS payment_methods (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    type VARCHAR(50) NOT NULL, -- credit_card, paypal, crypto, bank_transfer
    provider VARCHAR(100), -- stripe, paypal, etc.
    external_id VARCHAR(255), -- ID in payment provider system
    details JSONB NOT NULL, -- Encrypted payment details
    is_active BOOLEAN DEFAULT TRUE,
    is_verified BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS deposits (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    payment_method_id INTEGER REFERENCES payment_methods(id),
    amount DECIMAL(15,2) NOT NULL,
    fee DECIMAL(15,2) DEFAULT 0.00,
    net_amount DECIMAL(15,2) NOT NULL, -- amount - fee
    external_transaction_id VARCHAR(255),
    status VARCHAR(50) DEFAULT 'pending', -- pending, completed, failed, cancelled
    provider_response JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMP
);

CREATE TABLE IF NOT EXISTS withdrawals (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    payment_method_id INTEGER REFERENCES payment_methods(id),
    amount DECIMAL(15,2) NOT NULL,
    fee DECIMAL(15,2) DEFAULT 0.00,
    net_amount DECIMAL(15,2) NOT NULL, -- amount - fee
    external_transaction_id VARCHAR(255),
    status VARCHAR(50) DEFAULT 'pending',
    provider_response JSONB,
    requested_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    processed_at TIMESTAMP
);

-- Match prize pools
CREATE TABLE IF NOT EXISTS match_prizes (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    total_pool DECIMAL(15,2) DEFAULT 0.00,
    entry_fees DECIMAL(15,2) DEFAULT 0.00,
    sponsor_contribution DECIMAL(15,2) DEFAULT 0.00,
    house_rake DECIMAL(15,2) DEFAULT 0.00, -- Platform fee
    prize_distribution JSONB NOT NULL, -- How prizes are distributed (1st: 60%, 2nd: 30%, etc.)
    is_distributed BOOLEAN DEFAULT FALSE,
    distributed_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Prize payouts to participants
CREATE TABLE IF NOT EXISTS prize_payouts (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    participant_id INTEGER REFERENCES match_participants(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    rank_position INTEGER NOT NULL,
    prize_amount DECIMAL(15,2) NOT NULL,
    transaction_id INTEGER REFERENCES transactions(id),
    paid_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Referral system
CREATE TABLE IF NOT EXISTS referrals (
    id SERIAL PRIMARY KEY,
    referrer_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    referred_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    referral_code VARCHAR(50) NOT NULL,
    bonus_amount DECIMAL(10,2) DEFAULT 0.00,
    is_claimed BOOLEAN DEFAULT FALSE,
    claimed_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(referrer_id, referred_id)
);

-- Daily/weekly/monthly financial summaries for analytics
CREATE TABLE IF NOT EXISTS financial_summaries (
    id SERIAL PRIMARY KEY,
    summary_date DATE NOT NULL,
    period_type VARCHAR(20) NOT NULL, -- daily, weekly, monthly
    total_deposits DECIMAL(15,2) DEFAULT 0.00,
    total_withdrawals DECIMAL(15,2) DEFAULT 0.00,
    total_bets DECIMAL(15,2) DEFAULT 0.00,
    total_payouts DECIMAL(15,2) DEFAULT 0.00,
    house_revenue DECIMAL(15,2) DEFAULT 0.00,
    active_users INTEGER DEFAULT 0,
    new_users INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(summary_date, period_type)
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_user_wallets_user_id ON user_wallets(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(type);
CREATE INDEX IF NOT EXISTS idx_transactions_status ON transactions(status);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at);
CREATE INDEX IF NOT EXISTS idx_betting_markets_match_id ON betting_markets(match_id);
CREATE INDEX IF NOT EXISTS idx_betting_markets_active ON betting_markets(is_active);
CREATE INDEX IF NOT EXISTS idx_user_bets_user_id ON user_bets(user_id);
CREATE INDEX IF NOT EXISTS idx_user_bets_match_id ON user_bets(match_id);
CREATE INDEX IF NOT EXISTS idx_user_bets_status ON user_bets(status);
CREATE INDEX IF NOT EXISTS idx_deposits_user_id ON deposits(user_id);
CREATE INDEX IF NOT EXISTS idx_deposits_status ON deposits(status);
CREATE INDEX IF NOT EXISTS idx_withdrawals_user_id ON withdrawals(user_id);
CREATE INDEX IF NOT EXISTS idx_withdrawals_status ON withdrawals(status);

-- Apply update triggers
CREATE TRIGGER update_user_wallets_updated_at 
    BEFORE UPDATE ON user_wallets
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_betting_markets_updated_at 
    BEFORE UPDATE ON betting_markets
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();