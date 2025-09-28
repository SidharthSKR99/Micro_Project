-- =============================================
-- CODEWAR DATABASE INITIALIZATION SCRIPT
-- =============================================
-- This script creates the complete database schema
-- for the CodeWar interactive programming platform
--
-- Usage: psql -U username -d database_name -f init_database.sql
-- =============================================

-- Create database if not exists (run this separately as superuser)
-- CREATE DATABASE codewar_db;

-- Connect to the database
\c codewar_db;

-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- For similarity searches
CREATE EXTENSION IF NOT EXISTS "btree_gin"; -- For composite indexes

-- Set timezone
SET timezone = 'UTC';

-- =============================================
-- SCHEMA 1: AUTHENTICATION & USERS
-- =============================================
\echo 'Creating authentication schema...'
\i schemas/01_auth.sql

-- =============================================
-- SCHEMA 2: ARENA & MATCHES
-- =============================================
\echo 'Creating arena schema...'
\i schemas/02_arena.sql

-- =============================================
-- SCHEMA 3: MATCHMAKING & RATINGS
-- =============================================
\echo 'Creating matchmaking schema...'
\i schemas/03_matchmaking.sql

-- =============================================
-- SCHEMA 4: ECONOMY & BETTING
-- =============================================
\echo 'Creating economy schema...'
\i schemas/04_economy.sql

-- =============================================
-- SCHEMA 5: ANALYTICS & METRICS
-- =============================================
\echo 'Creating analytics schema...'
\i schemas/05_analytics.sql

-- =============================================
-- SCHEMA 6: CONTENT & LEARNING
-- =============================================
\echo 'Creating content schema...'
\i schemas/06_content.sql

-- =============================================
-- SCHEMA 7: COMMUNITY & SOCIAL
-- =============================================
\echo 'Creating community schema...'
\i schemas/07_community.sql

-- =============================================
-- CREATE FOREIGN KEY REFERENCES BETWEEN SCHEMAS
-- =============================================
\echo 'Creating cross-schema foreign keys...'

-- Arena references Content
ALTER TABLE matches ADD CONSTRAINT fk_matches_problem_id 
    FOREIGN KEY (problem_id) REFERENCES problems(id);

-- Analytics references Arena
ALTER TABLE code_analytics ADD CONSTRAINT fk_code_analytics_submission_id 
    FOREIGN KEY (submission_id) REFERENCES match_runs(id);

-- =============================================
-- CREATE VIEWS FOR COMMON QUERIES
-- =============================================
\echo 'Creating helpful views...'

-- User profile summary view
CREATE OR REPLACE VIEW user_profiles AS
SELECT 
    u.id,
    u.username,
    u.email,
    u.first_name,
    u.last_name,
    u.avatar_url,
    u.bio,
    u.country,
    u.created_at,
    u.last_login,
    ur.rating,
    ur.rank_tier,
    ur.rank_division,
    ur.matches_played,
    ur.matches_won,
    ur.win_rate,
    uw.balance,
    uw.total_earned
FROM users u
LEFT JOIN user_ratings ur ON u.id = ur.user_id AND ur.match_type = 'ranked'
LEFT JOIN user_wallets uw ON u.id = uw.user_id;

-- Active matches view
CREATE OR REPLACE VIEW active_matches AS
SELECT 
    m.id,
    m.title,
    m.type,
    m.format,
    m.status,
    m.current_participants,
    m.max_participants,
    m.duration_minutes,
    m.entry_fee,
    m.prize_pool,
    m.created_at,
    m.started_at,
    p.title as problem_title,
    p.difficulty as problem_difficulty,
    u.username as creator_username
FROM matches m
LEFT JOIN problems p ON m.problem_id = p.id
LEFT JOIN users u ON m.created_by = u.id
WHERE m.status IN ('waiting', 'starting', 'active');

-- Leaderboard view
CREATE OR REPLACE VIEW current_leaderboard AS
SELECT 
    ROW_NUMBER() OVER (PARTITION BY ur.match_type ORDER BY ur.rating DESC) as rank,
    u.username,
    u.avatar_url,
    u.country,
    ur.rating,
    ur.peak_rating,
    ur.rank_tier,
    ur.rank_division,
    ur.matches_played,
    ur.matches_won,
    ur.win_rate,
    ur.current_streak,
    ur.match_type,
    ur.last_match_at
FROM user_ratings ur
JOIN users u ON ur.user_id = u.id
WHERE u.is_active = true
ORDER BY ur.match_type, ur.rating DESC;

-- Problem statistics view
CREATE OR REPLACE VIEW problem_stats AS
SELECT 
    p.id,
    p.title,
    p.slug,
    p.difficulty,
    p.total_submissions,
    p.accepted_submissions,
    p.acceptance_rate,
    p.difficulty_rating,
    p.quality_rating,
    pc.name as category_name,
    COUNT(ptr.tag_id) as tag_count,
    p.created_at,
    u.username as author_username
FROM problems p
LEFT JOIN problem_categories pc ON p.category_id = pc.id
LEFT JOIN problem_tag_relations ptr ON p.id = ptr.problem_id
LEFT JOIN users u ON p.author_id = u.id
WHERE p.is_public = true
GROUP BY p.id, pc.name, u.username;

-- =============================================
-- CREATE FUNCTIONS FOR COMMON OPERATIONS
-- =============================================
\echo 'Creating utility functions...'

-- Function to calculate ELO rating changes
CREATE OR REPLACE FUNCTION calculate_elo_change(
    player_rating INTEGER,
    opponent_rating INTEGER,
    result DECIMAL, -- 1.0 for win, 0.5 for draw, 0.0 for loss
    k_factor INTEGER DEFAULT 32
) RETURNS INTEGER AS $$
BEGIN
    RETURN ROUND(k_factor * (result - (1.0 / (1.0 + POWER(10, (opponent_rating - player_rating) / 400.0)))));
END;
$$ LANGUAGE plpgsql;

-- Function to get user's current tier and division based on rating
CREATE OR REPLACE FUNCTION get_rank_tier_division(rating INTEGER)
RETURNS TABLE(tier VARCHAR(20), division INTEGER) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        CASE 
            WHEN rating < 800 THEN 'Bronze'
            WHEN rating < 1200 THEN 'Silver'
            WHEN rating < 1600 THEN 'Gold'
            WHEN rating < 2000 THEN 'Platinum'
            WHEN rating < 2400 THEN 'Diamond'
            WHEN rating < 2800 THEN 'Master'
            ELSE 'Grandmaster'
        END as tier,
        CASE 
            WHEN rating < 800 THEN GREATEST(1, LEAST(5, ((rating - 0) / 160) + 1))
            WHEN rating < 1200 THEN GREATEST(1, LEAST(5, ((rating - 800) / 80) + 1))
            WHEN rating < 1600 THEN GREATEST(1, LEAST(5, ((rating - 1200) / 80) + 1))
            WHEN rating < 2000 THEN GREATEST(1, LEAST(5, ((rating - 1600) / 80) + 1))
            WHEN rating < 2400 THEN GREATEST(1, LEAST(5, ((rating - 2000) / 80) + 1))
            WHEN rating < 2800 THEN GREATEST(1, LEAST(5, ((rating - 2400) / 80) + 1))
            ELSE 1
        END::INTEGER as division;
END;
$$ LANGUAGE plpgsql;

-- Function to get match statistics
CREATE OR REPLACE FUNCTION get_match_statistics(match_id_param INTEGER)
RETURNS TABLE(
    total_participants INTEGER,
    total_submissions INTEGER,
    successful_submissions INTEGER,
    average_solve_time DECIMAL,
    languages_used JSONB
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COUNT(DISTINCT mp.user_id)::INTEGER as total_participants,
        COUNT(mr.id)::INTEGER as total_submissions,
        COUNT(CASE WHEN mr.status = 'completed' AND mr.test_cases_passed = mr.test_cases_total THEN 1 END)::INTEGER as successful_submissions,
        AVG(CASE WHEN mr.status = 'completed' THEN mr.execution_time_ms / 1000.0 END)::DECIMAL as average_solve_time,
        jsonb_object_agg(mr.language, COUNT(mr.language)) as languages_used
    FROM match_participants mp
    LEFT JOIN match_runs mr ON mp.match_id = mr.match_id AND mp.user_id = mr.user_id
    WHERE mp.match_id = match_id_param
    GROUP BY mp.match_id;
END;
$$ LANGUAGE plpgsql;

-- =============================================
-- INSERT INITIAL DATA
-- =============================================
\echo 'Inserting initial data...'

-- Insert default problem categories
INSERT INTO problem_categories (name, slug, description, sort_order) VALUES
('Algorithms', 'algorithms', 'Algorithmic problem solving', 1),
('Data Structures', 'data-structures', 'Data structure implementation and usage', 2),
('Mathematics', 'mathematics', 'Mathematical problems and proofs', 3),
('Dynamic Programming', 'dynamic-programming', 'Problems requiring dynamic programming', 4),
('Graph Theory', 'graph-theory', 'Graph algorithms and theory', 5),
('String Processing', 'string-processing', 'String manipulation and algorithms', 6),
('Geometry', 'geometry', 'Computational geometry problems', 7),
('Number Theory', 'number-theory', 'Number theory and arithmetic', 8),
('Combinatorics', 'combinatorics', 'Combinatorial mathematics', 9),
('Game Theory', 'game-theory', 'Game theory and strategy', 10)
ON CONFLICT (slug) DO NOTHING;

-- Insert common problem tags
INSERT INTO problem_tags (name, slug, description, color) VALUES
('Easy', 'easy', 'Beginner-friendly problems', '#22C55E'),
('Medium', 'medium', 'Intermediate difficulty problems', '#F59E0B'),
('Hard', 'hard', 'Advanced difficulty problems', '#EF4444'),
('Array', 'array', 'Problems involving arrays', '#3B82F6'),
('Tree', 'tree', 'Tree data structure problems', '#10B981'),
('Graph', 'graph', 'Graph algorithm problems', '#8B5CF6'),
('Sorting', 'sorting', 'Sorting algorithm problems', '#F97316'),
('Searching', 'searching', 'Search algorithm problems', '#06B6D4'),
('Recursion', 'recursion', 'Problems using recursion', '#84CC16'),
('Implementation', 'implementation', 'Implementation-focused problems', '#6B7280')
ON CONFLICT (slug) DO NOTHING;

-- Insert default chat rooms
INSERT INTO chat_rooms (name, description, room_type, created_by) VALUES
('General', 'General discussion for all users', 'public', 1),
('Help', 'Get help with coding problems', 'public', 1),
('Random', 'Off-topic discussions', 'public', 1),
('Tournaments', 'Tournament announcements and discussion', 'public', 1)
ON CONFLICT (name) DO NOTHING;

-- Insert default forum categories
INSERT INTO forum_categories (name, slug, description, sort_order) VALUES
('General Discussion', 'general', 'General programming and platform discussion', 1),
('Problem Discussion', 'problems', 'Discuss specific coding problems', 2),
('Algorithm Help', 'algorithms', 'Get help with algorithms and data structures', 3),
('Platform Feedback', 'feedback', 'Suggestions and feedback for the platform', 4),
('Announcements', 'announcements', 'Official platform announcements', 0),
('Bug Reports', 'bugs', 'Report platform bugs and issues', 5)
ON CONFLICT (slug) DO NOTHING;

-- Insert sample achievement types
INSERT INTO achievement_types (name, description, category, rarity, points_value, requirements) VALUES
('First Victory', 'Win your first match', 'coding', 'common', 100, '{"matches_won": 1}'),
('Problem Solver', 'Solve 10 problems', 'coding', 'common', 200, '{"problems_solved": 10}'),
('Speed Demon', 'Solve a problem in under 30 seconds', 'coding', 'rare', 500, '{"fastest_solve_time": 30}'),
('Social Butterfly', 'Follow 10 other users', 'community', 'common', 50, '{"following_count": 10}'),
('Helpful', 'Get 50 upvotes on forum posts', 'community', 'uncommon', 300, '{"forum_upvotes": 50}'),
('High Roller', 'Place a bet of $100 or more', 'economy', 'rare', 400, '{"max_bet_amount": 100}'),
('Streak Master', 'Win 10 matches in a row', 'coding', 'epic', 1000, '{"win_streak": 10}'),
('Grandmaster', 'Reach Grandmaster rank', 'coding', 'legendary', 5000, '{"rank_tier": "Grandmaster"}')
ON CONFLICT (name) DO NOTHING;

-- Create initial season
INSERT INTO seasons (name, start_date, end_date, is_active, description) VALUES
('Season 1: Genesis', CURRENT_DATE, CURRENT_DATE + INTERVAL '3 months', true, 'The first competitive season of CodeWar')
ON CONFLICT DO NOTHING;

-- =============================================
-- GRANT PERMISSIONS (adjust as needed)
-- =============================================
\echo 'Setting up permissions...'

-- Create application user role (replace with your app user)
-- CREATE USER codewar_app WITH PASSWORD 'your_secure_password';
-- GRANT CONNECT ON DATABASE codewar_db TO codewar_app;
-- GRANT USAGE ON SCHEMA public TO codewar_app;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO codewar_app;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO codewar_app;

-- =============================================
-- FINAL SETUP
-- =============================================
\echo 'Database initialization complete!'
\echo 'Tables created: '
SELECT COUNT(*) as table_count FROM information_schema.tables WHERE table_schema = 'public';

\echo 'Next steps:'
\echo '1. Update your .env file with database credentials'
\echo '2. Run the backend server to test connections'
\echo '3. Use the seeds/ directory to add sample data'
\echo '4. Configure your application user permissions'