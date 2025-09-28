-- =============================================
-- ARENA SCHEMA: Matches, Participants & Runs
-- =============================================

-- Match types enum
CREATE TYPE match_type AS ENUM ('ranked', 'unranked', 'tournament', 'practice');
CREATE TYPE match_status AS ENUM ('waiting', 'starting', 'active', 'completed', 'cancelled');
CREATE TYPE match_format AS ENUM ('1v1', '1v1v1', 'team', 'battle_royale');

-- Matches table
CREATE TABLE IF NOT EXISTS matches (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    type match_type NOT NULL DEFAULT 'ranked',
    format match_format NOT NULL DEFAULT '1v1',
    status match_status NOT NULL DEFAULT 'waiting',
    problem_id INTEGER, -- Will reference content.problems
    max_participants INTEGER NOT NULL DEFAULT 2,
    current_participants INTEGER DEFAULT 0,
    duration_minutes INTEGER NOT NULL DEFAULT 30,
    entry_fee DECIMAL(10,2) DEFAULT 0.00,
    prize_pool DECIMAL(10,2) DEFAULT 0.00,
    created_by INTEGER REFERENCES users(id),
    spectator_mode BOOLEAN DEFAULT TRUE,
    betting_enabled BOOLEAN DEFAULT TRUE,
    started_at TIMESTAMP,
    ended_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    settings JSONB DEFAULT '{}' -- Match-specific settings
);

-- Match participants
CREATE TABLE IF NOT EXISTS match_participants (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    team VARCHAR(50), -- For team matches
    joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    left_at TIMESTAMP,
    final_score INTEGER DEFAULT 0,
    final_rank INTEGER,
    is_ready BOOLEAN DEFAULT FALSE,
    is_spectator BOOLEAN DEFAULT FALSE,
    UNIQUE(match_id, user_id)
);

-- Code runs/submissions during matches
CREATE TABLE IF NOT EXISTS match_runs (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    participant_id INTEGER REFERENCES match_participants(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    language VARCHAR(50) NOT NULL, -- python, javascript, java, cpp, etc.
    source_code TEXT NOT NULL,
    input_data TEXT,
    output_data TEXT,
    expected_output TEXT,
    status VARCHAR(50) NOT NULL, -- pending, running, completed, error, timeout
    execution_time_ms INTEGER,
    memory_usage_kb INTEGER,
    test_cases_passed INTEGER DEFAULT 0,
    test_cases_total INTEGER DEFAULT 0,
    score INTEGER DEFAULT 0,
    error_message TEXT,
    submitted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    executed_at TIMESTAMP,
    completed_at TIMESTAMP
);

-- Real-time match events (for live updates)
CREATE TABLE IF NOT EXISTS match_events (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id),
    event_type VARCHAR(50) NOT NULL, -- join, leave, submit, chat, system
    event_data JSONB NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Match chat messages
CREATE TABLE IF NOT EXISTS match_chat (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    message TEXT NOT NULL,
    message_type VARCHAR(20) DEFAULT 'chat', -- chat, system, announcement
    is_deleted BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Spectator tracking
CREATE TABLE IF NOT EXISTS match_spectators (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    left_at TIMESTAMP,
    is_active BOOLEAN DEFAULT TRUE,
    UNIQUE(match_id, user_id)
);

-- Match replays/recordings
CREATE TABLE IF NOT EXISTS match_replays (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    replay_data JSONB NOT NULL, -- Complete match state changes
    file_path VARCHAR(255), -- Path to detailed replay file
    duration_seconds INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_matches_status ON matches(status);
CREATE INDEX IF NOT EXISTS idx_matches_type ON matches(type);
CREATE INDEX IF NOT EXISTS idx_matches_created_by ON matches(created_by);
CREATE INDEX IF NOT EXISTS idx_matches_started_at ON matches(started_at);
CREATE INDEX IF NOT EXISTS idx_match_participants_match_id ON match_participants(match_id);
CREATE INDEX IF NOT EXISTS idx_match_participants_user_id ON match_participants(user_id);
CREATE INDEX IF NOT EXISTS idx_match_runs_match_id ON match_runs(match_id);
CREATE INDEX IF NOT EXISTS idx_match_runs_user_id ON match_runs(user_id);
CREATE INDEX IF NOT EXISTS idx_match_runs_submitted_at ON match_runs(submitted_at);
CREATE INDEX IF NOT EXISTS idx_match_events_match_id ON match_events(match_id);
CREATE INDEX IF NOT EXISTS idx_match_events_created_at ON match_events(created_at);
CREATE INDEX IF NOT EXISTS idx_match_chat_match_id ON match_chat(match_id);
CREATE INDEX IF NOT EXISTS idx_match_spectators_match_id ON match_spectators(match_id);

-- Apply update trigger to matches table
CREATE TRIGGER update_matches_updated_at 
    BEFORE UPDATE ON matches
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();