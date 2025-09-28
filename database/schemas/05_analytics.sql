-- =============================================
-- ANALYTICS SCHEMA: Performance Metrics & Summaries
-- =============================================

-- User performance analytics
CREATE TABLE IF NOT EXISTS user_analytics (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    date DATE DEFAULT CURRENT_DATE,
    
    -- Match statistics
    matches_played INTEGER DEFAULT 0,
    matches_won INTEGER DEFAULT 0,
    matches_lost INTEGER DEFAULT 0,
    matches_drawn INTEGER DEFAULT 0,
    
    -- Time statistics
    total_play_time_minutes INTEGER DEFAULT 0,
    average_match_duration_minutes DECIMAL(8,2),
    
    -- Code submission statistics
    total_submissions INTEGER DEFAULT 0,
    successful_submissions INTEGER DEFAULT 0,
    
    -- Language usage
    languages_used JSONB DEFAULT '{}', -- {"python": 5, "javascript": 3, ...}
    
    -- Problem solving statistics
    problems_attempted INTEGER DEFAULT 0,
    problems_solved INTEGER DEFAULT 0,
    average_solve_time_minutes DECIMAL(8,2),
    
    -- Efficiency metrics
    average_code_length INTEGER,
    average_execution_time_ms DECIMAL(10,2),
    average_memory_usage_kb DECIMAL(10,2),
    
    -- Rating changes
    rating_change INTEGER DEFAULT 0,
    peak_rating_achieved INTEGER,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, date)
);

-- Problem difficulty and solving statistics
CREATE TABLE IF NOT EXISTS problem_analytics (
    id SERIAL PRIMARY KEY,
    problem_id INTEGER, -- Will reference content.problems
    date DATE DEFAULT CURRENT_DATE,
    
    -- Attempt statistics
    total_attempts INTEGER DEFAULT 0,
    successful_solves INTEGER DEFAULT 0,
    solve_rate DECIMAL(5,2) DEFAULT 0.00,
    
    -- Time statistics
    average_solve_time_minutes DECIMAL(8,2),
    fastest_solve_time_minutes DECIMAL(8,2),
    
    -- Language preferences
    language_distribution JSONB DEFAULT '{}',
    
    -- Difficulty perception
    user_ratings JSONB DEFAULT '{}', -- User difficulty ratings
    average_user_rating DECIMAL(3,2),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(problem_id, date)
);

-- Match analytics
CREATE TABLE IF NOT EXISTS match_analytics (
    id SERIAL PRIMARY KEY,
    match_id INTEGER REFERENCES matches(id) ON DELETE CASCADE,
    
    -- Participation metrics
    participants_count INTEGER NOT NULL,
    spectators_count INTEGER DEFAULT 0,
    chat_messages_count INTEGER DEFAULT 0,
    
    -- Duration metrics
    planned_duration_minutes INTEGER,
    actual_duration_minutes INTEGER,
    
    -- Submission metrics
    total_submissions INTEGER DEFAULT 0,
    successful_submissions INTEGER DEFAULT 0,
    
    -- Betting metrics
    total_bets_placed INTEGER DEFAULT 0,
    total_betting_volume DECIMAL(15,2) DEFAULT 0.00,
    
    -- Engagement metrics
    average_spectator_duration_minutes DECIMAL(8,2),
    peak_concurrent_spectators INTEGER DEFAULT 0,
    
    -- Technical metrics
    server_response_time_ms DECIMAL(8,2),
    code_execution_time_ms DECIMAL(8,2),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Platform usage analytics (daily aggregates)
CREATE TABLE IF NOT EXISTS platform_analytics (
    id SERIAL PRIMARY KEY,
    date DATE DEFAULT CURRENT_DATE,
    
    -- User activity
    daily_active_users INTEGER DEFAULT 0,
    new_registrations INTEGER DEFAULT 0,
    returning_users INTEGER DEFAULT 0,
    
    -- Match activity
    matches_created INTEGER DEFAULT 0,
    matches_completed INTEGER DEFAULT 0,
    total_participants INTEGER DEFAULT 0,
    
    -- Economic activity
    total_deposits DECIMAL(15,2) DEFAULT 0.00,
    total_withdrawals DECIMAL(15,2) DEFAULT 0.00,
    total_betting_volume DECIMAL(15,2) DEFAULT 0.00,
    platform_revenue DECIMAL(15,2) DEFAULT 0.00,
    
    -- Content consumption
    problems_viewed INTEGER DEFAULT 0,
    problems_attempted INTEGER DEFAULT 0,
    solutions_submitted INTEGER DEFAULT 0,
    
    -- Technical metrics
    average_response_time_ms DECIMAL(8,2),
    error_rate DECIMAL(5,2) DEFAULT 0.00,
    uptime_percentage DECIMAL(5,2) DEFAULT 100.00,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(date)
);

-- User session analytics
CREATE TABLE IF NOT EXISTS session_analytics (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    session_start TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    session_end TIMESTAMP,
    duration_minutes INTEGER,
    
    -- Activities during session
    pages_visited INTEGER DEFAULT 0,
    matches_joined INTEGER DEFAULT 0,
    problems_viewed INTEGER DEFAULT 0,
    submissions_made INTEGER DEFAULT 0,
    bets_placed INTEGER DEFAULT 0,
    
    -- Engagement metrics
    bounce_rate BOOLEAN DEFAULT FALSE, -- Left after one page
    conversion_rate BOOLEAN DEFAULT FALSE, -- Completed desired action
    
    -- Technical data
    device_type VARCHAR(50), -- desktop, mobile, tablet
    browser VARCHAR(50),
    operating_system VARCHAR(50),
    country VARCHAR(3), -- ISO country code
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Real-time metrics (for dashboard)
CREATE TABLE IF NOT EXISTS real_time_metrics (
    id SERIAL PRIMARY KEY,
    metric_name VARCHAR(100) NOT NULL,
    metric_value DECIMAL(15,2) NOT NULL,
    metric_type VARCHAR(50) NOT NULL, -- counter, gauge, histogram
    tags JSONB DEFAULT '{}', -- Additional metadata
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- For efficient querying of recent data
    INDEX(metric_name, timestamp DESC)
);

-- A/B testing and feature analytics
CREATE TABLE IF NOT EXISTS feature_analytics (
    id SERIAL PRIMARY KEY,
    feature_name VARCHAR(100) NOT NULL,
    variant VARCHAR(50) NOT NULL, -- A, B, control, etc.
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    
    -- Interaction metrics
    impressions INTEGER DEFAULT 0,
    clicks INTEGER DEFAULT 0,
    conversions INTEGER DEFAULT 0,
    
    -- Time metrics
    time_to_first_interaction_seconds INTEGER,
    total_interaction_time_seconds INTEGER,
    
    -- Outcomes
    completed_goal BOOLEAN DEFAULT FALSE,
    goal_value DECIMAL(10,2) DEFAULT 0.00,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Code quality analytics
CREATE TABLE IF NOT EXISTS code_analytics (
    id SERIAL PRIMARY KEY,
    submission_id INTEGER, -- Will reference match_runs
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    
    -- Code metrics
    lines_of_code INTEGER,
    cyclomatic_complexity INTEGER,
    code_duplication_percentage DECIMAL(5,2),
    
    -- Style metrics
    style_score DECIMAL(5,2), -- 0-100
    naming_convention_score DECIMAL(5,2),
    comment_ratio DECIMAL(5,2),
    
    -- Performance metrics
    time_complexity VARCHAR(50), -- O(n), O(log n), etc.
    space_complexity VARCHAR(50),
    optimization_score DECIMAL(5,2),
    
    -- Language-specific metrics
    language_specific_metrics JSONB DEFAULT '{}',
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Behavioral analytics (user flows and patterns)
CREATE TABLE IF NOT EXISTS user_behavior_events (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    session_id VARCHAR(255),
    
    -- Event details
    event_type VARCHAR(100) NOT NULL, -- page_view, click, form_submit, etc.
    event_category VARCHAR(50), -- navigation, interaction, conversion
    event_data JSONB NOT NULL,
    
    -- Context
    page_url VARCHAR(500),
    referrer_url VARCHAR(500),
    user_agent TEXT,
    
    -- Timing
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    page_load_time_ms INTEGER,
    time_on_page_seconds INTEGER
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_user_analytics_user_id ON user_analytics(user_id);
CREATE INDEX IF NOT EXISTS idx_user_analytics_date ON user_analytics(date);
CREATE INDEX IF NOT EXISTS idx_problem_analytics_problem_id ON problem_analytics(problem_id);
CREATE INDEX IF NOT EXISTS idx_problem_analytics_date ON problem_analytics(date);
CREATE INDEX IF NOT EXISTS idx_match_analytics_match_id ON match_analytics(match_id);
CREATE INDEX IF NOT EXISTS idx_platform_analytics_date ON platform_analytics(date);
CREATE INDEX IF NOT EXISTS idx_session_analytics_user_id ON session_analytics(user_id);
CREATE INDEX IF NOT EXISTS idx_session_analytics_start ON session_analytics(session_start);
CREATE INDEX IF NOT EXISTS idx_real_time_metrics_name_time ON real_time_metrics(metric_name, timestamp DESC);
CREATE INDEX IF NOT EXISTS idx_feature_analytics_feature ON feature_analytics(feature_name, variant);
CREATE INDEX IF NOT EXISTS idx_code_analytics_user_id ON code_analytics(user_id);
CREATE INDEX IF NOT EXISTS idx_user_behavior_user_id ON user_behavior_events(user_id);
CREATE INDEX IF NOT EXISTS idx_user_behavior_session_id ON user_behavior_events(session_id);
CREATE INDEX IF NOT EXISTS idx_user_behavior_timestamp ON user_behavior_events(timestamp);

-- Apply update triggers
CREATE TRIGGER update_user_analytics_updated_at 
    BEFORE UPDATE ON user_analytics
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_problem_analytics_updated_at 
    BEFORE UPDATE ON problem_analytics
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_feature_analytics_updated_at 
    BEFORE UPDATE ON feature_analytics
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();