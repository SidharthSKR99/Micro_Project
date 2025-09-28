const express = require('express');
const { query } = require('../../config/database');
const { authenticateToken, optionalAuth } = require('../middleware/auth');
const router = express.Router();

// Get user analytics dashboard
router.get('/user/:userId?', authenticateToken, async (req, res) => {
  try {
    const targetUserId = req.params.userId || req.user.userId;

    const analyticsResult = await query(`
      SELECT * FROM user_analytics 
      WHERE user_id = $1 
      ORDER BY date DESC 
      LIMIT 30
    `, [targetUserId]);

    const skillsResult = await query(`
      SELECT * FROM user_skills 
      WHERE user_id = $1 
      ORDER BY skill_level DESC
    `, [targetUserId]);

    res.json({
      analytics: analyticsResult.rows,
      skills: skillsResult.rows
    });

  } catch (error) {
    console.error('Get user analytics error:', error);
    res.status(500).json({ message: 'Failed to fetch user analytics' });
  }
});

// Get platform analytics (public summary)
router.get('/platform', optionalAuth, async (req, res) => {
  try {
    const { days = 7 } = req.query;

    const platformResult = await query(`
      SELECT * FROM platform_analytics 
      WHERE date >= CURRENT_DATE - INTERVAL '${parseInt(days)} days'
      ORDER BY date DESC
    `);

    const summaryResult = await query(`
      SELECT 
        SUM(daily_active_users) as total_active_users,
        SUM(new_registrations) as total_new_users,
        SUM(matches_completed) as total_matches,
        AVG(average_response_time_ms) as avg_response_time
      FROM platform_analytics
      WHERE date >= CURRENT_DATE - INTERVAL '${parseInt(days)} days'
    `);

    res.json({
      dailyStats: platformResult.rows,
      summary: summaryResult.rows[0]
    });

  } catch (error) {
    console.error('Get platform analytics error:', error);
    res.status(500).json({ message: 'Failed to fetch platform analytics' });
  }
});

// Get match analytics
router.get('/matches/:matchId', async (req, res) => {
  try {
    const { matchId } = req.params;

    const matchAnalyticsResult = await query(
      'SELECT * FROM match_analytics WHERE match_id = $1',
      [matchId]
    );

    res.json({
      analytics: matchAnalyticsResult.rows[0] || {}
    });

  } catch (error) {
    console.error('Get match analytics error:', error);
    res.status(500).json({ message: 'Failed to fetch match analytics' });
  }
});

module.exports = router;