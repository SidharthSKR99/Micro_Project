const express = require('express');
const { query } = require('../../config/database');
const { authenticateToken, optionalAuth } = require('../middleware/auth');
const router = express.Router();

// Get problems list
router.get('/problems', optionalAuth, async (req, res) => {
  try {
    const { difficulty, category, tags, limit = 20, offset = 0, search } = req.query;

    let whereClause = 'WHERE p.is_public = true';
    const params = [];
    let paramIndex = 1;

    if (difficulty) {
      whereClause += ` AND p.difficulty = $${paramIndex}`;
      params.push(parseInt(difficulty));
      paramIndex++;
    }

    if (category) {
      whereClause += ` AND pc.slug = $${paramIndex}`;
      params.push(category);
      paramIndex++;
    }

    if (search) {
      whereClause += ` AND (p.title ILIKE $${paramIndex} OR p.description ILIKE $${paramIndex})`;
      params.push(`%${search}%`);
      paramIndex++;
    }

    const problemsResult = await query(`
      SELECT 
        p.id, p.title, p.slug, p.description, p.difficulty,
        p.total_submissions, p.accepted_submissions, p.acceptance_rate,
        p.difficulty_rating, p.quality_rating, p.created_at,
        pc.name as category_name, pc.slug as category_slug,
        u.username as author_username,
        CASE WHEN $${paramIndex} IS NOT NULL THEN 
          EXISTS(SELECT 1 FROM user_bookmarks ub WHERE ub.user_id = $${paramIndex} AND ub.content_type = 'problem' AND ub.content_id = p.id)
        ELSE false END as is_bookmarked
      FROM problems p
      LEFT JOIN problem_categories pc ON p.category_id = pc.id
      LEFT JOIN users u ON p.author_id = u.id
      ${whereClause}
      ORDER BY p.created_at DESC
      LIMIT $${paramIndex + 1} OFFSET $${paramIndex + 2}
    `, [...params, req.user?.userId || null, limit, offset]);

    res.json({
      problems: problemsResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: problemsResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get problems error:', error);
    res.status(500).json({ message: 'Failed to fetch problems' });
  }
});

// Get problem details
router.get('/problems/:problemId', optionalAuth, async (req, res) => {
  try {
    const { problemId } = req.params;

    const problemResult = await query(`
      SELECT 
        p.*,
        pc.name as category_name, pc.slug as category_slug,
        u.username as author_username
      FROM problems p
      LEFT JOIN problem_categories pc ON p.category_id = pc.id
      LEFT JOIN users u ON p.author_id = u.id
      WHERE p.id = $1 AND p.is_public = true
    `, [problemId]);

    if (problemResult.rows.length === 0) {
      return res.status(404).json({ message: 'Problem not found' });
    }

    const problem = problemResult.rows[0];

    // Get tags
    const tagsResult = await query(`
      SELECT pt.name, pt.slug, pt.color
      FROM problem_tags pt
      JOIN problem_tag_relations ptr ON pt.id = ptr.tag_id
      WHERE ptr.problem_id = $1
    `, [problemId]);

    // Get test cases (only sample ones for public view)
    const testCasesResult = await query(
      'SELECT input, expected_output, explanation FROM problem_test_cases WHERE problem_id = $1 AND is_sample = true',
      [problemId]
    );

    res.json({
      problem,
      tags: tagsResult.rows,
      sampleTestCases: testCasesResult.rows
    });

  } catch (error) {
    console.error('Get problem details error:', error);
    res.status(500).json({ message: 'Failed to fetch problem details' });
  }
});

// Get problem categories
router.get('/categories', async (req, res) => {
  try {
    const categoriesResult = await query(
      'SELECT * FROM problem_categories WHERE is_active = true ORDER BY sort_order, name'
    );

    res.json({
      categories: categoriesResult.rows
    });

  } catch (error) {
    console.error('Get categories error:', error);
    res.status(500).json({ message: 'Failed to fetch categories' });
  }
});

// Get problem tags
router.get('/tags', async (req, res) => {
  try {
    const tagsResult = await query(
      'SELECT * FROM problem_tags ORDER BY usage_count DESC, name'
    );

    res.json({
      tags: tagsResult.rows
    });

  } catch (error) {
    console.error('Get tags error:', error);
    res.status(500).json({ message: 'Failed to fetch tags' });
  }
});

// Get learning paths
router.get('/learning-paths', optionalAuth, async (req, res) => {
  try {
    const { limit = 20, offset = 0 } = req.query;

    const pathsResult = await query(`
      SELECT 
        lp.*,
        u.username as author_username,
        CASE WHEN $3 IS NOT NULL THEN 
          EXISTS(SELECT 1 FROM user_learning_progress ulp WHERE ulp.user_id = $3 AND ulp.path_id = lp.id)
        ELSE false END as is_enrolled
      FROM learning_paths lp
      LEFT JOIN users u ON lp.author_id = u.id
      WHERE lp.is_published = true
      ORDER BY lp.is_featured DESC, lp.created_at DESC
      LIMIT $1 OFFSET $2
    `, [limit, offset, req.user?.userId || null]);

    res.json({
      learningPaths: pathsResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: pathsResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get learning paths error:', error);
    res.status(500).json({ message: 'Failed to fetch learning paths' });
  }
});

// Get learning path details
router.get('/learning-paths/:pathId', optionalAuth, async (req, res) => {
  try {
    const { pathId } = req.params;

    const pathResult = await query(`
      SELECT 
        lp.*,
        u.username as author_username
      FROM learning_paths lp
      LEFT JOIN users u ON lp.author_id = u.id
      WHERE lp.id = $1 AND lp.is_published = true
    `, [pathId]);

    if (pathResult.rows.length === 0) {
      return res.status(404).json({ message: 'Learning path not found' });
    }

    const path = pathResult.rows[0];

    // Get modules
    const modulesResult = await query(`
      SELECT * FROM learning_modules 
      WHERE path_id = $1 AND is_published = true
      ORDER BY sort_order
    `, [pathId]);

    // Get user progress if authenticated
    let progress = null;
    if (req.user) {
      const progressResult = await query(
        'SELECT * FROM user_learning_progress WHERE user_id = $1 AND path_id = $2',
        [req.user.userId, pathId]
      );
      progress = progressResult.rows[0] || null;
    }

    res.json({
      path,
      modules: modulesResult.rows,
      progress
    });

  } catch (error) {
    console.error('Get learning path details error:', error);
    res.status(500).json({ message: 'Failed to fetch learning path details' });
  }
});

// Bookmark/unbookmark content
router.post('/bookmarks', authenticateToken, async (req, res) => {
  try {
    const { contentType, contentId, notes = '' } = req.body;

    if (!contentType || !contentId) {
      return res.status(400).json({ message: 'Content type and ID are required' });
    }

    const result = await query(`
      INSERT INTO user_bookmarks (user_id, content_type, content_id, notes)
      VALUES ($1, $2, $3, $4)
      ON CONFLICT (user_id, content_type, content_id)
      DO UPDATE SET notes = $4, created_at = CURRENT_TIMESTAMP
      RETURNING *
    `, [req.user.userId, contentType, contentId, notes]);

    res.json({
      message: 'Bookmark added successfully',
      bookmark: result.rows[0]
    });

  } catch (error) {
    console.error('Bookmark content error:', error);
    res.status(500).json({ message: 'Failed to bookmark content' });
  }
});

// Get user bookmarks
router.get('/bookmarks', authenticateToken, async (req, res) => {
  try {
    const { contentType, limit = 20, offset = 0 } = req.query;

    let whereClause = 'WHERE user_id = $1';
    const params = [req.user.userId];
    let paramIndex = 2;

    if (contentType) {
      whereClause += ` AND content_type = $${paramIndex}`;
      params.push(contentType);
      paramIndex++;
    }

    const bookmarksResult = await query(`
      SELECT * FROM user_bookmarks 
      ${whereClause}
      ORDER BY created_at DESC
      LIMIT $${paramIndex} OFFSET $${paramIndex + 1}
    `, [...params, limit, offset]);

    res.json({
      bookmarks: bookmarksResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: bookmarksResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get bookmarks error:', error);
    res.status(500).json({ message: 'Failed to fetch bookmarks' });
  }
});

module.exports = router;