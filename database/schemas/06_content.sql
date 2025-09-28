-- =============================================
-- CONTENT SCHEMA: Problems, Editorials & Learning
-- =============================================

-- Problem categories and tags
CREATE TABLE IF NOT EXISTS problem_categories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL,
    slug VARCHAR(100) UNIQUE NOT NULL,
    description TEXT,
    parent_id INTEGER REFERENCES problem_categories(id),
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS problem_tags (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) UNIQUE NOT NULL,
    slug VARCHAR(50) UNIQUE NOT NULL,
    description TEXT,
    color VARCHAR(7) DEFAULT '#3B82F6', -- Hex color for UI
    usage_count INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Coding problems
CREATE TABLE IF NOT EXISTS problems (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    slug VARCHAR(255) UNIQUE NOT NULL,
    description TEXT NOT NULL,
    difficulty INTEGER DEFAULT 1, -- 1-10 scale
    category_id INTEGER REFERENCES problem_categories(id),
    
    -- Problem content
    problem_statement TEXT NOT NULL,
    input_format TEXT,
    output_format TEXT,
    constraints TEXT,
    sample_input TEXT,
    sample_output TEXT,
    explanation TEXT,
    
    -- Problem metadata
    time_limit_seconds INTEGER DEFAULT 2,
    memory_limit_mb INTEGER DEFAULT 256,
    source VARCHAR(255), -- Original contest/platform
    author_id INTEGER REFERENCES users(id),
    
    -- Statistics
    total_submissions INTEGER DEFAULT 0,
    accepted_submissions INTEGER DEFAULT 0,
    acceptance_rate DECIMAL(5,2) DEFAULT 0.00,
    difficulty_rating DECIMAL(3,2), -- User-rated difficulty
    quality_rating DECIMAL(3,2), -- User-rated quality
    
    -- Status flags
    is_public BOOLEAN DEFAULT TRUE,
    is_approved BOOLEAN DEFAULT FALSE,
    is_featured BOOLEAN DEFAULT FALSE,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Problem-tag relationships (many-to-many)
CREATE TABLE IF NOT EXISTS problem_tag_relations (
    problem_id INTEGER REFERENCES problems(id) ON DELETE CASCADE,
    tag_id INTEGER REFERENCES problem_tags(id) ON DELETE CASCADE,
    PRIMARY KEY (problem_id, tag_id)
);

-- Test cases for problems
CREATE TABLE IF NOT EXISTS problem_test_cases (
    id SERIAL PRIMARY KEY,
    problem_id INTEGER REFERENCES problems(id) ON DELETE CASCADE,
    input TEXT NOT NULL,
    expected_output TEXT NOT NULL,
    is_sample BOOLEAN DEFAULT FALSE, -- Visible to users
    is_pretest BOOLEAN DEFAULT FALSE, -- Run during contest
    weight DECIMAL(3,2) DEFAULT 1.00, -- For scoring
    time_limit_override INTEGER, -- Override problem's time limit
    memory_limit_override INTEGER, -- Override problem's memory limit
    explanation TEXT, -- Why this test case is important
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Editorial/solution content
CREATE TABLE IF NOT EXISTS problem_editorials (
    id SERIAL PRIMARY KEY,
    problem_id INTEGER UNIQUE REFERENCES problems(id) ON DELETE CASCADE,
    author_id INTEGER REFERENCES users(id),
    
    -- Editorial content
    title VARCHAR(255) NOT NULL,
    approach_summary TEXT,
    detailed_explanation TEXT NOT NULL,
    complexity_analysis TEXT,
    alternative_approaches TEXT,
    common_mistakes TEXT,
    related_problems TEXT,
    
    -- Code solutions in different languages
    solutions JSONB DEFAULT '{}', -- {"python": "code", "java": "code", ...}
    
    -- Metadata
    difficulty_explanation TEXT,
    prerequisites TEXT[], -- Required knowledge
    learning_objectives TEXT[],
    
    -- Status
    is_published BOOLEAN DEFAULT FALSE,
    views_count INTEGER DEFAULT 0,
    helpful_votes INTEGER DEFAULT 0,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- User ratings and reviews for problems
CREATE TABLE IF NOT EXISTS problem_reviews (
    id SERIAL PRIMARY KEY,
    problem_id INTEGER REFERENCES problems(id) ON DELETE CASCADE,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    
    -- Ratings (1-5 scale)
    difficulty_rating INTEGER CHECK (difficulty_rating >= 1 AND difficulty_rating <= 5),
    quality_rating INTEGER CHECK (quality_rating >= 1 AND quality_rating <= 5),
    clarity_rating INTEGER CHECK (clarity_rating >= 1 AND clarity_rating <= 5),
    
    -- Review content
    review_text TEXT,
    pros TEXT,
    cons TEXT,
    tips TEXT,
    
    -- Metadata
    solve_time_minutes INTEGER,
    attempts_to_solve INTEGER DEFAULT 1,
    is_helpful BOOLEAN,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(problem_id, user_id)
);

-- Learning paths and courses
CREATE TABLE IF NOT EXISTS learning_paths (
    id SERIAL PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    slug VARCHAR(255) UNIQUE NOT NULL,
    description TEXT,
    full_description TEXT,
    
    -- Path metadata
    difficulty_level INTEGER DEFAULT 1, -- 1-5 (Beginner to Expert)
    estimated_duration_hours INTEGER,
    prerequisites TEXT[],
    learning_objectives TEXT[],
    target_audience TEXT,
    
    -- Content organization
    path_order INTEGER DEFAULT 0,
    is_linear BOOLEAN DEFAULT TRUE, -- Must complete in order
    
    -- Status and visibility
    is_published BOOLEAN DEFAULT FALSE,
    is_featured BOOLEAN DEFAULT FALSE,
    author_id INTEGER REFERENCES users(id),
    
    -- Statistics
    enrolled_users INTEGER DEFAULT 0,
    completed_users INTEGER DEFAULT 0,
    average_rating DECIMAL(3,2),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Learning path content (lessons/modules)
CREATE TABLE IF NOT EXISTS learning_modules (
    id SERIAL PRIMARY KEY,
    path_id INTEGER REFERENCES learning_paths(id) ON DELETE CASCADE,
    
    -- Module content
    title VARCHAR(255) NOT NULL,
    description TEXT,
    content TEXT NOT NULL, -- Markdown/HTML content
    module_type VARCHAR(50) DEFAULT 'lesson', -- lesson, quiz, practice, project
    
    -- Organization
    sort_order INTEGER NOT NULL,
    is_optional BOOLEAN DEFAULT FALSE,
    
    -- Requirements
    estimated_duration_minutes INTEGER,
    prerequisites INTEGER[], -- Array of module IDs that must be completed first
    
    -- Status
    is_published BOOLEAN DEFAULT TRUE,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Problems assigned to learning modules
CREATE TABLE IF NOT EXISTS module_problems (
    id SERIAL PRIMARY KEY,
    module_id INTEGER REFERENCES learning_modules(id) ON DELETE CASCADE,
    problem_id INTEGER REFERENCES problems(id) ON DELETE CASCADE,
    sort_order INTEGER DEFAULT 0,
    is_required BOOLEAN DEFAULT TRUE,
    points_value INTEGER DEFAULT 100,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(module_id, problem_id)
);

-- User progress in learning paths
CREATE TABLE IF NOT EXISTS user_learning_progress (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    path_id INTEGER REFERENCES learning_paths(id) ON DELETE CASCADE,
    
    -- Progress tracking
    enrolled_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    last_activity_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- Progress metrics
    modules_completed INTEGER DEFAULT 0,
    modules_total INTEGER,
    progress_percentage DECIMAL(5,2) DEFAULT 0.00,
    time_spent_minutes INTEGER DEFAULT 0,
    
    -- Performance
    problems_solved INTEGER DEFAULT 0,
    problems_attempted INTEGER DEFAULT 0,
    average_score DECIMAL(5,2),
    
    UNIQUE(user_id, path_id)
);

-- User progress in individual modules
CREATE TABLE IF NOT EXISTS user_module_progress (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    module_id INTEGER REFERENCES learning_modules(id) ON DELETE CASCADE,
    
    -- Progress tracking
    started_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMP,
    last_activity_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- Performance
    completion_percentage DECIMAL(5,2) DEFAULT 0.00,
    time_spent_minutes INTEGER DEFAULT 0,
    score DECIMAL(5,2),
    attempts INTEGER DEFAULT 0,
    
    -- Status
    is_completed BOOLEAN DEFAULT FALSE,
    is_skipped BOOLEAN DEFAULT FALSE,
    
    UNIQUE(user_id, module_id)
);

-- Bookmarks/favorites
CREATE TABLE IF NOT EXISTS user_bookmarks (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    content_type VARCHAR(50) NOT NULL, -- problem, editorial, learning_path
    content_id INTEGER NOT NULL,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, content_type, content_id)
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_problems_difficulty ON problems(difficulty);
CREATE INDEX IF NOT EXISTS idx_problems_category_id ON problems(category_id);
CREATE INDEX IF NOT EXISTS idx_problems_is_public ON problems(is_public);
CREATE INDEX IF NOT EXISTS idx_problems_acceptance_rate ON problems(acceptance_rate);
CREATE INDEX IF NOT EXISTS idx_problem_test_cases_problem_id ON problem_test_cases(problem_id);
CREATE INDEX IF NOT EXISTS idx_problem_editorials_problem_id ON problem_editorials(problem_id);
CREATE INDEX IF NOT EXISTS idx_problem_reviews_problem_id ON problem_reviews(problem_id);
CREATE INDEX IF NOT EXISTS idx_problem_reviews_user_id ON problem_reviews(user_id);
CREATE INDEX IF NOT EXISTS idx_learning_paths_is_published ON learning_paths(is_published);
CREATE INDEX IF NOT EXISTS idx_learning_modules_path_id ON learning_modules(path_id);
CREATE INDEX IF NOT EXISTS idx_module_problems_module_id ON module_problems(module_id);
CREATE INDEX IF NOT EXISTS idx_user_learning_progress_user_id ON user_learning_progress(user_id);
CREATE INDEX IF NOT EXISTS idx_user_learning_progress_path_id ON user_learning_progress(path_id);
CREATE INDEX IF NOT EXISTS idx_user_module_progress_user_id ON user_module_progress(user_id);
CREATE INDEX IF NOT EXISTS idx_user_bookmarks_user_id ON user_bookmarks(user_id);

-- Full text search indexes
CREATE INDEX IF NOT EXISTS idx_problems_search ON problems USING gin(to_tsvector('english', title || ' ' || description));
CREATE INDEX IF NOT EXISTS idx_learning_paths_search ON learning_paths USING gin(to_tsvector('english', title || ' ' || description));

-- Apply update triggers
CREATE TRIGGER update_problems_updated_at 
    BEFORE UPDATE ON problems
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_problem_editorials_updated_at 
    BEFORE UPDATE ON problem_editorials
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_problem_reviews_updated_at 
    BEFORE UPDATE ON problem_reviews
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_learning_paths_updated_at 
    BEFORE UPDATE ON learning_paths
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_learning_modules_updated_at 
    BEFORE UPDATE ON learning_modules
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();