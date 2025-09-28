-- =============================================
-- SAMPLE DATA FOR CODEWAR PLATFORM
-- =============================================
-- Run this after the main database initialization
-- This creates sample users, problems, and matches for development

-- Insert sample problems
INSERT INTO problems (title, slug, description, difficulty, category_id, problem_statement, input_format, output_format, constraints, sample_input, sample_output, explanation, time_limit_seconds, memory_limit_mb, is_public, is_approved) VALUES

('Two Sum', 'two-sum', 'Find two numbers that add up to a target sum', 1, 1, 
'Given an array of integers nums and an integer target, return indices of the two numbers such that they add up to target.

You may assume that each input would have exactly one solution, and you may not use the same element twice.

You can return the answer in any order.',
'First line contains n (number of elements) and target.
Second line contains n space-separated integers.',
'Two space-separated integers representing the indices.',
'• 2 ≤ n ≤ 10^4
• -10^9 ≤ nums[i] ≤ 10^9
• -10^9 ≤ target ≤ 10^9',
'4 9
2 7 11 15',
'0 1',
'nums[0] + nums[1] = 2 + 7 = 9, so we return [0, 1].',
2, 256, true, true),

('Reverse String', 'reverse-string', 'Reverse a string in-place', 1, 6,
'Write a function that reverses a string. The input string is given as an array of characters s.

You must do this by modifying the input array in-place with O(1) extra memory.',
'A single line containing the string to reverse.',
'The reversed string.',
'• 1 ≤ s.length ≤ 10^5
• s[i] is a printable ASCII character',
'hello',
'olleh',
'We reverse each character in the string.',
1, 256, true, true),

('Valid Parentheses', 'valid-parentheses', 'Check if parentheses are properly matched', 2, 2,
'Given a string s containing just the characters ''('', '')'', ''{'', ''}'', ''['' and '']'', determine if the input string is valid.

An input string is valid if:
1. Open brackets must be closed by the same type of brackets.
2. Open brackets must be closed in the correct order.',
'A single line containing the string of parentheses.',
'Print "valid" if the parentheses are properly matched, "invalid" otherwise.',
'• 1 ≤ s.length ≤ 10^4
• s consists of parentheses only: ''()[]{}''',
'()[]{}',
'valid',
'All brackets are properly matched and closed in the correct order.',
1, 256, true, true),

('Binary Search', 'binary-search', 'Implement binary search algorithm', 2, 1,
'Given an array of integers nums which is sorted in ascending order, and an integer target, write a function to search target in nums. If target exists, then return its index. Otherwise, return -1.

You must write an algorithm with O(log n) runtime complexity.',
'First line contains n (size of array) and target.
Second line contains n sorted integers.',
'The index of target if found, -1 otherwise.',
'• 1 ≤ n ≤ 10^4
• -10^4 < nums[i], target < 10^4
• All integers in nums are unique
• nums is sorted in ascending order',
'6 0
-1 0 3 5 9 12',
'1',
'The target 0 is found at index 1.',
1, 256, true, true),

('Merge Two Sorted Lists', 'merge-sorted-lists', 'Merge two sorted linked lists', 3, 2,
'You are given the heads of two sorted linked lists list1 and list2.

Merge the two lists in a sorted manner and return the head of the merged linked list.

The list should be made by splicing together the nodes of the first two lists.',
'First line contains n1 (size of first list).
Second line contains n1 sorted integers.
Third line contains n2 (size of second list).
Fourth line contains n2 sorted integers.',
'Space-separated integers representing the merged sorted list.',
'• 0 ≤ n1, n2 ≤ 50
• -100 ≤ Node.val ≤ 100
• Both lists are sorted in non-decreasing order',
'3
1 2 4
3
1 3 4',
'1 1 2 3 4 4',
'We merge the two lists maintaining the sorted order.',
2, 256, true, true);

-- Add test cases for problems
INSERT INTO problem_test_cases (problem_id, input, expected_output, is_sample, weight) VALUES
-- Two Sum test cases
(1, '4 9\n2 7 11 15', '0 1', true, 1.0),
(1, '3 6\n3 2 4', '1 2', false, 1.0),
(1, '2 6\n3 3', '0 1', false, 1.0),

-- Reverse String test cases
(2, 'hello', 'olleh', true, 1.0),
(2, 'Hannah', 'hannaH', false, 1.0),
(2, 'a', 'a', false, 1.0),

-- Valid Parentheses test cases
(3, '()[]{}', 'valid', true, 1.0),
(3, '([)]', 'invalid', false, 1.0),
(3, '((', 'invalid', false, 1.0),

-- Binary Search test cases
(4, '6 0\n-1 0 3 5 9 12', '1', true, 1.0),
(4, '6 13\n-1 0 3 5 9 12', '-1', false, 1.0),
(4, '1 5\n5', '0', false, 1.0),

-- Merge Sorted Lists test cases
(5, '3\n1 2 4\n3\n1 3 4', '1 1 2 3 4 4', true, 1.0),
(5, '0\n\n2\n1 2', '1 2', false, 1.0),
(5, '1\n1\n0\n', '1', false, 1.0);

-- Tag problems
INSERT INTO problem_tag_relations (problem_id, tag_id) VALUES
(1, 4), -- Two Sum -> Array
(1, 8), -- Two Sum -> Searching
(2, 6), -- Reverse String -> String
(2, 9), -- Reverse String -> Implementation  
(3, 5), -- Valid Parentheses -> Tree (stack)
(3, 9), -- Valid Parentheses -> Implementation
(4, 4), -- Binary Search -> Array
(4, 8), -- Binary Search -> Searching
(5, 5), -- Merge Lists -> Tree (linked list)
(5, 7); -- Merge Lists -> Sorting

-- Create sample learning path
INSERT INTO learning_paths (title, slug, description, difficulty_level, estimated_duration_hours, is_published, author_id) VALUES
('Programming Fundamentals', 'programming-fundamentals', 'Learn the basics of programming through hands-on coding challenges', 1, 20, true, 1);

-- Add modules to learning path
INSERT INTO learning_modules (path_id, title, description, content, sort_order, estimated_duration_minutes) VALUES
(1, 'Arrays and Basic Operations', 'Learn to work with arrays and perform basic operations', 
'# Arrays and Basic Operations

Arrays are fundamental data structures that store elements in contiguous memory locations. In this module, you will learn:

## Topics Covered
- Array declaration and initialization
- Accessing array elements
- Common array operations
- Two-pointer technique

## Key Concepts
- Index-based access
- Time complexity of operations
- Memory efficiency

Let''s start with some basic problems to get familiar with arrays!', 
1, 60),

(1, 'String Manipulation', 'Master string operations and algorithms',
'# String Manipulation

Strings are sequences of characters and are used extensively in programming. This module covers:

## Topics Covered
- String operations
- Character manipulation
- String reversal and rotation
- Pattern matching basics

## Key Concepts
- ASCII values
- String immutability
- In-place operations

Practice with various string problems to build your skills!',
2, 45);

-- Link problems to modules
INSERT INTO module_problems (module_id, problem_id, sort_order, is_required) VALUES
(1, 1, 1, true),  -- Two Sum in Arrays module
(1, 4, 2, true),  -- Binary Search in Arrays module
(2, 2, 1, true),  -- Reverse String in Strings module
(2, 3, 2, false); -- Valid Parentheses in Strings module (optional)

-- Insert some sample users (passwords are 'password123' hashed with bcrypt)
-- Note: In a real application, users would register through the API
INSERT INTO users (username, email, password_hash, first_name, last_name, country, is_verified) VALUES
('admin', 'admin@codewar.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LexE', 'Admin', 'User', 'US', true),
('alice_codes', 'alice@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LexE', 'Alice', 'Johnson', 'US', true),
('bob_builder', 'bob@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LexE', 'Bob', 'Builder', 'CA', true),
('charlie_dev', 'charlie@example.com', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LexE', 'Charlie', 'Developer', 'UK', true);

-- Create wallets for sample users
INSERT INTO user_wallets (user_id, balance, total_earned) VALUES
(1, 1000.00, 1000.00),
(2, 250.50, 250.50),
(3, 150.25, 150.25),
(4, 300.75, 300.75);

-- Create sample match
INSERT INTO matches (title, description, type, format, problem_id, max_participants, duration_minutes, created_by, current_participants, status) VALUES
('Beginner Battle #1', 'A friendly match for beginners using the Two Sum problem', 'unranked', '1v1', 1, 2, 30, 2, 0, 'waiting');

-- Add some sample ratings
INSERT INTO user_ratings (user_id, match_type, rating, matches_played, matches_won, win_rate, rank_tier, rank_division) VALUES
(2, 'ranked', 1250, 15, 9, 60.00, 'Silver', 3),
(2, 'unranked', 1100, 8, 5, 62.50, 'Silver', 1),
(3, 'ranked', 1450, 22, 14, 63.64, 'Gold', 2),
(3, 'unranked', 1300, 12, 8, 66.67, 'Silver', 5),
(4, 'ranked', 1680, 28, 18, 64.29, 'Gold', 4),
(4, 'unranked', 1520, 18, 12, 66.67, 'Gold', 1);

-- Add some user skills
INSERT INTO user_skills (user_id, skill_category, skill_level, problems_solved, accuracy_percentage) VALUES
(2, 'algorithms', 65, 12, 75.5),
(2, 'data_structures', 58, 8, 70.2),
(3, 'algorithms', 72, 18, 82.1),
(3, 'data_structures', 68, 14, 78.9),
(4, 'algorithms', 78, 25, 85.6),
(4, 'data_structures', 75, 22, 81.3);

-- Add some sample achievements progress
INSERT INTO user_achievements (user_id, achievement_type_id, progress, is_unlocked, unlocked_at) VALUES
(2, 1, '{"matches_won": 9}', true, CURRENT_TIMESTAMP - INTERVAL '5 days'),
(2, 2, '{"problems_solved": 12}', true, CURRENT_TIMESTAMP - INTERVAL '3 days'),
(3, 1, '{"matches_won": 14}', true, CURRENT_TIMESTAMP - INTERVAL '7 days'),
(3, 2, '{"problems_solved": 18}', true, CURRENT_TIMESTAMP - INTERVAL '4 days'),
(3, 4, '{"following_count": 3}', false, null),
(4, 1, '{"matches_won": 18}', true, CURRENT_TIMESTAMP - INTERVAL '10 days'),
(4, 2, '{"problems_solved": 25}', true, CURRENT_TIMESTAMP - INTERVAL '6 days'),
(4, 3, '{"fastest_solve_time": 25}', true, CURRENT_TIMESTAMP - INTERVAL '2 days');

-- Add some sample platform analytics
INSERT INTO platform_analytics (date, daily_active_users, new_registrations, matches_created, matches_completed, total_deposits, total_betting_volume, platform_revenue) VALUES
(CURRENT_DATE - INTERVAL '7 days', 45, 8, 12, 10, 450.50, 125.75, 35.25),
(CURRENT_DATE - INTERVAL '6 days', 52, 6, 15, 13, 380.25, 98.50, 28.60),
(CURRENT_DATE - INTERVAL '5 days', 48, 9, 11, 9, 520.75, 140.25, 42.15),
(CURRENT_DATE - INTERVAL '4 days', 61, 12, 18, 16, 680.00, 185.50, 55.80),
(CURRENT_DATE - INTERVAL '3 days', 58, 7, 14, 12, 415.30, 110.75, 33.25),
(CURRENT_DATE - INTERVAL '2 days', 66, 10, 20, 17, 725.50, 205.25, 61.75),
(CURRENT_DATE - INTERVAL '1 day', 73, 15, 22, 19, 890.75, 245.50, 73.65);

-- Add user follows for social features
INSERT INTO user_follows (follower_id, following_id) VALUES
(2, 3),
(2, 4),
(3, 4),
(4, 2);

-- Print completion message
SELECT 'Sample data inserted successfully!' as message;