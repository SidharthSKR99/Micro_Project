const express = require('express');
const { query, transaction } = require('../../config/database');
const { authenticateToken, optionalAuth } = require('../middleware/auth');
const router = express.Router();

// Get leaderboard
router.get('/leaderboard', optionalAuth, async (req, res) => {
  try {
    const { matchType = 'ranked', limit = 50, offset = 0 } = req.query;

    const leaderboardResult = await query(`
      SELECT 
        ROW_NUMBER() OVER (ORDER BY ur.rating DESC) as rank,
        u.id, u.username, u.avatar_url, u.country,
        ur.rating, ur.peak_rating, ur.rank_tier, ur.rank_division,
        ur.matches_played, ur.matches_won, ur.win_rate, ur.current_streak,
        ur.last_match_at,
        CASE WHEN $4 IS NOT NULL THEN (u.id = $4) ELSE false END as is_current_user
      FROM user_ratings ur
      JOIN users u ON ur.user_id = u.id
      WHERE ur.match_type = $1 AND u.is_active = true AND ur.matches_played >= 10
      ORDER BY ur.rating DESC
      LIMIT $2 OFFSET $3
    `, [matchType, limit, offset, req.user?.userId || null]);

    res.json({
      leaderboard: leaderboardResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: leaderboardResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get leaderboard error:', error);
    res.status(500).json({ message: 'Failed to fetch leaderboard' });
  }
});

// Get user's ranking and nearby players
router.get('/ranking/:userId?', authenticateToken, async (req, res) => {
  try {
    const targetUserId = req.params.userId || req.user.userId;
    const { matchType = 'ranked' } = req.query;

    const userRankResult = await query(`
      WITH ranked_users AS (
        SELECT 
          ROW_NUMBER() OVER (ORDER BY ur.rating DESC) as rank,
          ur.user_id, ur.rating, ur.rank_tier, ur.rank_division,
          ur.matches_played, ur.matches_won, ur.win_rate
        FROM user_ratings ur
        JOIN users u ON ur.user_id = u.id
        WHERE ur.match_type = $1 AND u.is_active = true AND ur.matches_played >= 10
      )
      SELECT * FROM ranked_users WHERE user_id = $2
    `, [matchType, targetUserId]);

    if (userRankResult.rows.length === 0) {
      return res.status(404).json({ message: 'User ranking not found' });
    }

    const userRank = userRankResult.rows[0];

    // Get nearby players (±10 ranks)
    const nearbyResult = await query(`
      WITH ranked_users AS (
        SELECT 
          ROW_NUMBER() OVER (ORDER BY ur.rating DESC) as rank,
          u.id, u.username, u.avatar_url, u.country,
          ur.rating, ur.peak_rating, ur.rank_tier, ur.rank_division,
          ur.matches_played, ur.matches_won, ur.win_rate, ur.current_streak
        FROM user_ratings ur
        JOIN users u ON ur.user_id = u.id
        WHERE ur.match_type = $1 AND u.is_active = true AND ur.matches_played >= 10
      )
      SELECT * FROM ranked_users 
      WHERE rank BETWEEN $2 - 10 AND $2 + 10
      ORDER BY rank
    `, [matchType, userRank.rank]);

    res.json({
      userRank,
      nearbyPlayers: nearbyResult.rows
    });

  } catch (error) {
    console.error('Get ranking error:', error);
    res.status(500).json({ message: 'Failed to fetch ranking' });
  }
});

// Join matchmaking queue
router.post('/queue/join', authenticateToken, async (req, res) => {
  try {
    const { matchType = 'ranked', matchFormat = '1v1', preferredDuration = 30 } = req.body;

    // Get user's current rating for matchmaking
    const ratingResult = await query(
      'SELECT rating FROM user_ratings WHERE user_id = $1 AND match_type = $2',
      [req.user.userId, matchType]
    );

    if (ratingResult.rows.length === 0) {
      return res.status(400).json({ message: 'User rating not found for this match type' });
    }

    const userRating = ratingResult.rows[0].rating;

    // Check if already in queue
    const existingQueue = await query(
      'SELECT id FROM matchmaking_queue WHERE user_id = $1 AND is_active = true',
      [req.user.userId]
    );

    if (existingQueue.rows.length > 0) {
      return res.status(400).json({ message: 'Already in matchmaking queue' });
    }

    // Calculate rating range for matchmaking
    const ratingVariance = 200; // ±200 rating points
    const ratingMin = userRating - ratingVariance;
    const ratingMax = userRating + ratingVariance;

    // Add to queue
    const queueResult = await query(`
      INSERT INTO matchmaking_queue 
      (user_id, match_type, match_format, preferred_duration, rating_range_min, rating_range_max)
      VALUES ($1, $2, $3, $4, $5, $6)
      RETURNING id, joined_at
    `, [req.user.userId, matchType, matchFormat, preferredDuration, ratingMin, ratingMax]);

    // Estimate wait time (simplified logic)
    const queueSizeResult = await query(
      'SELECT COUNT(*) as queue_size FROM matchmaking_queue WHERE is_active = true AND match_type = $1',
      [matchType]
    );

    const estimatedWaitSeconds = Math.max(30, queueSizeResult.rows[0].queue_size * 15);

    res.json({
      message: 'Joined matchmaking queue',
      queueId: queueResult.rows[0].id,
      estimatedWaitSeconds,
      joinedAt: queueResult.rows[0].joined_at
    });

  } catch (error) {
    console.error('Join queue error:', error);
    res.status(500).json({ message: 'Failed to join matchmaking queue' });
  }
});

// Leave matchmaking queue
router.post('/queue/leave', authenticateToken, async (req, res) => {
  try {
    const result = await query(
      'DELETE FROM matchmaking_queue WHERE user_id = $1 AND is_active = true RETURNING id',
      [req.user.userId]
    );

    if (result.rows.length === 0) {
      return res.status(400).json({ message: 'Not currently in queue' });
    }

    res.json({ message: 'Left matchmaking queue' });

  } catch (error) {
    console.error('Leave queue error:', error);
    res.status(500).json({ message: 'Failed to leave matchmaking queue' });
  }
});

// Get matchmaking status
router.get('/queue/status', authenticateToken, async (req, res) => {
  try {
    const queueResult = await query(
      'SELECT * FROM matchmaking_queue WHERE user_id = $1 AND is_active = true',
      [req.user.userId]
    );

    if (queueResult.rows.length === 0) {
      return res.json({ inQueue: false });
    }

    const queue = queueResult.rows[0];
    const waitTime = Date.now() - new Date(queue.joined_at).getTime();

    res.json({
      inQueue: true,
      queue,
      waitTimeSeconds: Math.floor(waitTime / 1000)
    });

  } catch (error) {
    console.error('Get queue status error:', error);
    res.status(500).json({ message: 'Failed to fetch queue status' });
  }
});

// Get user's rating history
router.get('/rating-history/:userId?', authenticateToken, async (req, res) => {
  try {
    const targetUserId = req.params.userId || req.user.userId;
    const { matchType = 'ranked', limit = 50 } = req.query;

    const historyResult = await query(`
      SELECT 
        rh.rating_before, rh.rating_after, rh.rating_change,
        rh.opponent_rating, rh.match_result, rh.created_at,
        m.title as match_title, m.type as match_type
      FROM rating_history rh
      LEFT JOIN matches m ON rh.match_id = m.id
      WHERE rh.user_id = $1 AND rh.match_type = $2
      ORDER BY rh.created_at DESC
      LIMIT $3
    `, [targetUserId, matchType, limit]);

    res.json({
      history: historyResult.rows
    });

  } catch (error) {
    console.error('Get rating history error:', error);
    res.status(500).json({ message: 'Failed to fetch rating history' });
  }
});

// Update matchmaking preferences
router.put('/preferences', authenticateToken, async (req, res) => {
  try {
    const {
      preferredLanguages = [],
      difficultyRangeMin = 1,
      difficultyRangeMax = 5,
      maxWaitTimeMinutes = 5,
      allowRatingVariance = 200,
      preferBalancedMatches = true,
      avoidRecentOpponents = true
    } = req.body;

    const result = await query(`
      INSERT INTO matchmaking_preferences 
      (user_id, preferred_languages, difficulty_range_min, difficulty_range_max,
       max_wait_time_minutes, allow_rating_variance, prefer_balanced_matches, avoid_recent_opponents)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
      ON CONFLICT (user_id) 
      DO UPDATE SET
        preferred_languages = $2,
        difficulty_range_min = $3,
        difficulty_range_max = $4,
        max_wait_time_minutes = $5,
        allow_rating_variance = $6,
        prefer_balanced_matches = $7,
        avoid_recent_opponents = $8,
        updated_at = CURRENT_TIMESTAMP
      RETURNING *
    `, [
      req.user.userId, preferredLanguages, difficultyRangeMin, difficultyRangeMax,
      maxWaitTimeMinutes, allowRatingVariance, preferBalancedMatches, avoidRecentOpponents
    ]);

    res.json({
      message: 'Preferences updated successfully',
      preferences: result.rows[0]
    });

  } catch (error) {
    console.error('Update preferences error:', error);
    res.status(500).json({ message: 'Failed to update preferences' });
  }
});

// Get matchmaking preferences
router.get('/preferences', authenticateToken, async (req, res) => {
  try {
    const result = await query(
      'SELECT * FROM matchmaking_preferences WHERE user_id = $1',
      [req.user.userId]
    );

    if (result.rows.length === 0) {
      // Return default preferences
      return res.json({
        preferredLanguages: [],
        difficultyRangeMin: 1,
        difficultyRangeMax: 5,
        maxWaitTimeMinutes: 5,
        allowRatingVariance: 200,
        preferBalancedMatches: true,
        avoidRecentOpponents: true
      });
    }

    res.json(result.rows[0]);

  } catch (error) {
    console.error('Get preferences error:', error);
    res.status(500).json({ message: 'Failed to fetch preferences' });
  }
});

module.exports = router;