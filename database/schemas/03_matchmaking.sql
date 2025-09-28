-- =============================================
-- MATCHMAKING SCHEMA: Ratings & Skills
-- =============================================

-- User ratings for different match types
CREATE TABLE IF NOT EXISTS user_ratings (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    match_type match_type NOT NULL,
    rating INTEGER DEFAULT 1000, -- ELO-style rating
    peak_rating INTEGER DEFAULT 1000,
    matches_played INTEGER DEFAULT 0,
    matches_won INTEGER DEFAULT 0,
    matches_lost INTEGER DEFAULT 0,
    win_rate DECIMAL(5,2) DEFAULT 0.00,
    current_streak INTEGER DEFAULT 0, -- Positive for wins, negative for losses
    best_streak INTEGER DEFAULT 0,
    rank_tier VARCHAR(20) DEFAULT 'Bronze', -- Bronze, Silver, Gold, Platinum, Diamond, Master, Grandmaster
    rank_division INTEGER DEFAULT 1, -- 1-5 within each tier
    is_provisional BOOLEAN DEFAULT TRUE, -- First 10 matches are provisional
    last_match_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, match_type)
);

-- Rating history for tracking progress
CREATE TABLE IF NOT EXISTS rating_history (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    match_id INTEGER REFERENCES matches(id) ON DELETE SET NULL,
    match_type match_type NOT NULL,
    rating_before INTEGER NOT NULL,
    rating_after INTEGER NOT NULL,
    rating_change INTEGER NOT NULL,
    opponent_rating INTEGER, -- Average opponent rating
    match_result VARCHAR(20) NOT NULL, -- win, loss, draw
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Skill graph - detailed performance tracking
CREATE TABLE IF NOT EXISTS user_skills (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    skill_category VARCHAR(50) NOT NULL, -- algorithms, data_structures, math, implementation, etc.
    skill_level INTEGER DEFAULT 0, -- 0-100 proficiency
    experience_points INTEGER DEFAULT 0,
    problems_solved INTEGER DEFAULT 0,
    average_time_minutes DECIMAL(8,2),
    best_time_minutes DECIMAL(8,2),
    accuracy_percentage DECIMAL(5,2) DEFAULT 0.00,
    last_practiced TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, skill_category)
);

-- Matchmaking queue
CREATE TABLE IF NOT EXISTS matchmaking_queue (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    match_type match_type NOT NULL,
    match_format match_format NOT NULL DEFAULT '1v1',
    preferred_duration INTEGER DEFAULT 30,
    rating_range_min INTEGER,
    rating_range_max INTEGER,
    joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    estimated_wait_seconds INTEGER,
    is_active BOOLEAN DEFAULT TRUE
);

-- Matchmaking preferences
CREATE TABLE IF NOT EXISTS matchmaking_preferences (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    preferred_languages TEXT[], -- Array of programming languages
    difficulty_range_min INTEGER DEFAULT 1,
    difficulty_range_max INTEGER DEFAULT 5,
    max_wait_time_minutes INTEGER DEFAULT 5,
    allow_rating_variance INTEGER DEFAULT 200,
    prefer_balanced_matches BOOLEAN DEFAULT TRUE,
    avoid_recent_opponents BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id)
);

-- Recent opponents (to avoid immediate rematches)
CREATE TABLE IF NOT EXISTS recent_opponents (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    opponent_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    last_match_id INTEGER REFERENCES matches(id) ON DELETE SET NULL,
    last_played_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    match_count INTEGER DEFAULT 1
);

-- Leaderboards (materialized view for performance)
CREATE TABLE IF NOT EXISTS leaderboard_snapshots (
    id SERIAL PRIMARY KEY,
    match_type match_type NOT NULL,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    username VARCHAR(50) NOT NULL,
    rating INTEGER NOT NULL,
    rank_position INTEGER NOT NULL,
    matches_played INTEGER NOT NULL,
    win_rate DECIMAL(5,2) NOT NULL,
    tier VARCHAR(20) NOT NULL,
    division INTEGER NOT NULL,
    snapshot_date DATE DEFAULT CURRENT_DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(match_type, user_id, snapshot_date)
);

-- Seasonal rankings
CREATE TABLE IF NOT EXISTS seasons (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    is_active BOOLEAN DEFAULT FALSE,
    description TEXT,
    rewards JSONB DEFAULT '{}',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS seasonal_ratings (
    id SERIAL PRIMARY KEY,
    season_id INTEGER REFERENCES seasons(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    match_type match_type NOT NULL,
    final_rating INTEGER NOT NULL,
    final_rank INTEGER,
    matches_played INTEGER NOT NULL,
    peak_rating INTEGER NOT NULL,
    rewards_claimed BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(season_id, user_id, match_type)
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_user_ratings_user_id ON user_ratings(user_id);
CREATE INDEX IF NOT EXISTS idx_user_ratings_match_type ON user_ratings(match_type);
CREATE INDEX IF NOT EXISTS idx_user_ratings_rating ON user_ratings(rating DESC);
CREATE INDEX IF NOT EXISTS idx_rating_history_user_id ON rating_history(user_id);
CREATE INDEX IF NOT EXISTS idx_rating_history_match_id ON rating_history(match_id);
CREATE INDEX IF NOT EXISTS idx_rating_history_created_at ON rating_history(created_at);
CREATE INDEX IF NOT EXISTS idx_user_skills_user_id ON user_skills(user_id);
CREATE INDEX IF NOT EXISTS idx_user_skills_category ON user_skills(skill_category);
CREATE INDEX IF NOT EXISTS idx_matchmaking_queue_active ON matchmaking_queue(is_active, joined_at);
CREATE INDEX IF NOT EXISTS idx_matchmaking_queue_user_id ON matchmaking_queue(user_id);
CREATE INDEX IF NOT EXISTS idx_leaderboard_snapshots_type_rank ON leaderboard_snapshots(match_type, rank_position);
CREATE INDEX IF NOT EXISTS idx_recent_opponents_user_id ON recent_opponents(user_id);

-- Apply update triggers
CREATE TRIGGER update_user_ratings_updated_at 
    BEFORE UPDATE ON user_ratings
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_user_skills_updated_at 
    BEFORE UPDATE ON user_skills
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_matchmaking_preferences_updated_at 
    BEFORE UPDATE ON matchmaking_preferences
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();