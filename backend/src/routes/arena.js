const express = require('express');
const { query, transaction } = require('../../config/database');
const { authenticateToken, optionalAuth } = require('../middleware/auth');
const router = express.Router();

// Get active matches (public endpoint with optional auth)
router.get('/matches', optionalAuth, async (req, res) => {
  try {
    const { type, status, limit = 20, offset = 0 } = req.query;

    let whereClause = 'WHERE 1=1';
    const params = [];
    let paramIndex = 1;

    if (type) {
      whereClause += ` AND m.type = $${paramIndex}`;
      params.push(type);
      paramIndex++;
    }

    if (status) {
      whereClause += ` AND m.status = $${paramIndex}`;
      params.push(status);
      paramIndex++;
    }

    const matchesResult = await query(`
      SELECT 
        m.id, m.title, m.description, m.type, m.format, m.status,
        m.current_participants, m.max_participants, m.duration_minutes,
        m.entry_fee, m.prize_pool, m.created_at, m.started_at,
        p.title as problem_title, p.difficulty as problem_difficulty,
        u.username as creator_username,
        CASE WHEN $${paramIndex} IS NOT NULL THEN 
          EXISTS(SELECT 1 FROM match_participants mp WHERE mp.match_id = m.id AND mp.user_id = $${paramIndex})
        ELSE false END as is_participant
      FROM matches m
      LEFT JOIN problems p ON m.problem_id = p.id
      LEFT JOIN users u ON m.created_by = u.id
      ${whereClause}
      ORDER BY 
        CASE m.status 
          WHEN 'waiting' THEN 1
          WHEN 'starting' THEN 2
          WHEN 'active' THEN 3
          ELSE 4
        END,
        m.created_at DESC
      LIMIT $${paramIndex + 1} OFFSET $${paramIndex + 2}
    `, [...params, req.user?.userId || null, limit, offset]);

    res.json({
      matches: matchesResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: matchesResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get matches error:', error);
    res.status(500).json({ message: 'Failed to fetch matches' });
  }
});

// Create a new match
router.post('/matches', authenticateToken, async (req, res) => {
  try {
    const {
      title,
      description,
      type = 'ranked',
      format = '1v1',
      problemId,
      maxParticipants = 2,
      durationMinutes = 30,
      entryFee = 0,
      spectatorMode = true,
      bettingEnabled = true
    } = req.body;

    if (!title || !problemId) {
      return res.status(400).json({ message: 'Title and problem ID are required' });
    }

    // Verify problem exists
    const problemResult = await query(
      'SELECT id, title FROM problems WHERE id = $1 AND is_public = true',
      [problemId]
    );

    if (problemResult.rows.length === 0) {
      return res.status(404).json({ message: 'Problem not found' });
    }

    const result = await transaction(async (client) => {
      // Create match
      const matchResult = await client.query(`
        INSERT INTO matches (
          title, description, type, format, problem_id, max_participants,
          duration_minutes, entry_fee, created_by, spectator_mode, betting_enabled,
          current_participants
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, 1)
        RETURNING *
      `, [
        title, description, type, format, problemId, maxParticipants,
        durationMinutes, entryFee, req.user.userId, spectatorMode, bettingEnabled
      ]);

      const match = matchResult.rows[0];

      // Add creator as participant
      await client.query(
        'INSERT INTO match_participants (match_id, user_id, is_ready) VALUES ($1, $2, true)',
        [match.id, req.user.userId]
      );

      // If there's an entry fee, handle payment
      if (entryFee > 0) {
        const walletResult = await client.query(
          'SELECT balance FROM user_wallets WHERE user_id = $1',
          [req.user.userId]
        );

        if (walletResult.rows.length === 0 || walletResult.rows[0].balance < entryFee) {
          throw new Error('Insufficient balance for entry fee');
        }

        // Deduct entry fee
        await client.query(
          'UPDATE user_wallets SET balance = balance - $1, frozen_balance = frozen_balance + $1 WHERE user_id = $2',
          [entryFee, req.user.userId]
        );

        // Record transaction
        await client.query(`
          INSERT INTO transactions (user_id, type, amount, balance_before, reference_type, reference_id, description)
          VALUES ($1, 'match_entry', $2, $3, 'match', $4, 'Entry fee for match: ' || $5)
        `, [req.user.userId, -entryFee, walletResult.rows[0].balance, match.id, title]);
      }

      return match;
    });

    res.status(201).json({
      message: 'Match created successfully',
      match: result
    });

  } catch (error) {
    console.error('Create match error:', error);
    if (error.message === 'Insufficient balance for entry fee') {
      res.status(400).json({ message: error.message });
    } else {
      res.status(500).json({ message: 'Failed to create match' });
    }
  }
});

// Join a match
router.post('/matches/:matchId/join', authenticateToken, async (req, res) => {
  try {
    const { matchId } = req.params;

    const result = await transaction(async (client) => {
      // Get match details
      const matchResult = await client.query(
        'SELECT * FROM matches WHERE id = $1',
        [matchId]
      );

      if (matchResult.rows.length === 0) {
        throw new Error('Match not found');
      }

      const match = matchResult.rows[0];

      if (match.status !== 'waiting') {
        throw new Error('Match is not accepting new participants');
      }

      if (match.current_participants >= match.max_participants) {
        throw new Error('Match is full');
      }

      // Check if user is already a participant
      const participantResult = await client.query(
        'SELECT id FROM match_participants WHERE match_id = $1 AND user_id = $2',
        [matchId, req.user.userId]
      );

      if (participantResult.rows.length > 0) {
        throw new Error('Already joined this match');
      }

      // Handle entry fee if required
      if (match.entry_fee > 0) {
        const walletResult = await client.query(
          'SELECT balance FROM user_wallets WHERE user_id = $1',
          [req.user.userId]
        );

        if (walletResult.rows.length === 0 || walletResult.rows[0].balance < match.entry_fee) {
          throw new Error('Insufficient balance for entry fee');
        }

        // Deduct entry fee
        await client.query(
          'UPDATE user_wallets SET balance = balance - $1, frozen_balance = frozen_balance + $1 WHERE user_id = $2',
          [match.entry_fee, req.user.userId]
        );

        // Record transaction
        await client.query(`
          INSERT INTO transactions (user_id, type, amount, balance_before, reference_type, reference_id, description)
          VALUES ($1, 'match_entry', $2, $3, 'match', $4, 'Entry fee for match: ' || $5)
        `, [req.user.userId, -match.entry_fee, walletResult.rows[0].balance, matchId, match.title]);
      }

      // Add participant
      await client.query(
        'INSERT INTO match_participants (match_id, user_id) VALUES ($1, $2)',
        [matchId, req.user.userId]
      );

      // Update match participant count
      await client.query(
        'UPDATE matches SET current_participants = current_participants + 1 WHERE id = $1',
        [matchId]
      );

      return match;
    });

    res.json({
      message: 'Successfully joined match',
      matchId: parseInt(matchId)
    });

  } catch (error) {
    console.error('Join match error:', error);
    const statusCode = ['Match not found', 'Insufficient balance for entry fee'].includes(error.message) ? 400 : 500;
    res.status(statusCode).json({ message: error.message });
  }
});

// Leave a match
router.post('/matches/:matchId/leave', authenticateToken, async (req, res) => {
  try {
    const { matchId } = req.params;

    const result = await transaction(async (client) => {
      // Get match and participant details
      const matchResult = await client.query(`
        SELECT m.*, mp.id as participant_id, mp.user_id
        FROM matches m
        JOIN match_participants mp ON m.id = mp.match_id
        WHERE m.id = $1 AND mp.user_id = $2
      `, [matchId, req.user.userId]);

      if (matchResult.rows.length === 0) {
        throw new Error('Not a participant in this match');
      }

      const match = matchResult.rows[0];

      if (match.status === 'active') {
        throw new Error('Cannot leave active match');
      }

      // Remove participant
      await client.query(
        'DELETE FROM match_participants WHERE match_id = $1 AND user_id = $2',
        [matchId, req.user.userId]
      );

      // Update match participant count
      const updatedMatch = await client.query(
        'UPDATE matches SET current_participants = current_participants - 1 WHERE id = $1 RETURNING current_participants',
        [matchId]
      );

      // Refund entry fee if match hasn't started
      if (match.entry_fee > 0) {
        await client.query(
          'UPDATE user_wallets SET balance = balance + $1, frozen_balance = frozen_balance - $1 WHERE user_id = $2',
          [match.entry_fee, req.user.userId]
        );

        // Record refund transaction
        await client.query(`
          INSERT INTO transactions (user_id, type, amount, balance_after, reference_type, reference_id, description)
          VALUES ($1, 'bet_refund', $2, (SELECT balance FROM user_wallets WHERE user_id = $1), 'match', $3, 'Entry fee refund for match: ' || $4)
        `, [req.user.userId, match.entry_fee, matchId, match.title]);
      }

      // If match is empty, delete it (unless it's the creator)
      if (updatedMatch.rows[0].current_participants === 0 && match.created_by !== req.user.userId) {
        await client.query('UPDATE matches SET status = $1 WHERE id = $2', ['cancelled', matchId]);
      }

      return match;
    });

    res.json({
      message: 'Successfully left match',
      matchId: parseInt(matchId)
    });

  } catch (error) {
    console.error('Leave match error:', error);
    const statusCode = ['Not a participant in this match', 'Cannot leave active match'].includes(error.message) ? 400 : 500;
    res.status(statusCode).json({ message: error.message });
  }
});

// Get match details with participants
router.get('/matches/:matchId', optionalAuth, async (req, res) => {
  try {
    const { matchId } = req.params;

    const matchResult = await query(`
      SELECT 
        m.*,
        p.title as problem_title, p.description as problem_description,
        p.difficulty as problem_difficulty, p.time_limit_seconds,
        u.username as creator_username
      FROM matches m
      LEFT JOIN problems p ON m.problem_id = p.id
      LEFT JOIN users u ON m.created_by = u.id
      WHERE m.id = $1
    `, [matchId]);

    if (matchResult.rows.length === 0) {
      return res.status(404).json({ message: 'Match not found' });
    }

    const match = matchResult.rows[0];

    // Get participants
    const participantsResult = await query(`
      SELECT 
        u.id, u.username, u.avatar_url, u.country,
        mp.joined_at, mp.is_ready, mp.final_score, mp.final_rank,
        ur.rating, ur.rank_tier, ur.rank_division
      FROM match_participants mp
      JOIN users u ON mp.user_id = u.id
      LEFT JOIN user_ratings ur ON u.id = ur.user_id AND ur.match_type = $2
      WHERE mp.match_id = $1
      ORDER BY mp.joined_at
    `, [matchId, match.type]);

    // Get recent submissions if user is a participant
    let submissions = [];
    if (req.user) {
      const submissionsResult = await query(`
        SELECT 
          id, language, source_code, status, execution_time_ms,
          test_cases_passed, test_cases_total, score, submitted_at
        FROM match_runs
        WHERE match_id = $1 AND user_id = $2
        ORDER BY submitted_at DESC
        LIMIT 10
      `, [matchId, req.user.userId]);

      submissions = submissionsResult.rows;
    }

    res.json({
      match,
      participants: participantsResult.rows,
      submissions,
      isParticipant: req.user ? participantsResult.rows.some(p => p.id === req.user.userId) : false
    });

  } catch (error) {
    console.error('Get match details error:', error);
    res.status(500).json({ message: 'Failed to fetch match details' });
  }
});

// Submit code for a match
router.post('/matches/:matchId/submit', authenticateToken, async (req, res) => {
  try {
    const { matchId } = req.params;
    const { language, sourceCode } = req.body;

    if (!language || !sourceCode) {
      return res.status(400).json({ message: 'Language and source code are required' });
    }

    // Verify user is a participant and match is active
    const matchResult = await query(`
      SELECT m.*, mp.id as participant_id
      FROM matches m
      JOIN match_participants mp ON m.id = mp.match_id
      WHERE m.id = $1 AND mp.user_id = $2
    `, [matchId, req.user.userId]);

    if (matchResult.rows.length === 0) {
      return res.status(403).json({ message: 'Not a participant in this match' });
    }

    const match = matchResult.rows[0];

    if (match.status !== 'active') {
      return res.status(400).json({ message: 'Match is not active' });
    }

    // Create submission record
    const submissionResult = await query(`
      INSERT INTO match_runs (
        match_id, participant_id, user_id, language, source_code, status
      ) VALUES ($1, $2, $3, $4, $5, 'pending')
      RETURNING id, submitted_at
    `, [matchId, match.participant_id, req.user.userId, language, sourceCode]);

    const submission = submissionResult.rows[0];

    // TODO: Here you would integrate with a code execution service
    // For now, we'll simulate execution with a timeout
    setTimeout(async () => {
      try {
        // Simulate code execution results
        const success = Math.random() > 0.3; // 70% success rate
        const executionTime = Math.floor(Math.random() * 2000) + 100; // 100-2100ms
        const testCasesPassed = success ? 10 : Math.floor(Math.random() * 8);
        const testCasesTotal = 10;
        const score = Math.floor((testCasesPassed / testCasesTotal) * 100);

        await query(`
          UPDATE match_runs 
          SET status = $1, execution_time_ms = $2, test_cases_passed = $3, 
              test_cases_total = $4, score = $5, completed_at = CURRENT_TIMESTAMP
          WHERE id = $6
        `, [
          success ? 'completed' : 'error',
          executionTime,
          testCasesPassed,
          testCasesTotal,
          score,
          submission.id
        ]);

        // Update participant score if this is their best submission
        await query(`
          UPDATE match_participants 
          SET final_score = GREATEST(final_score, $1)
          WHERE id = $2
        `, [score, match.participant_id]);

      } catch (error) {
        console.error('Simulated execution error:', error);
      }
    }, 2000);

    res.status(201).json({
      message: 'Code submitted successfully',
      submission: {
        id: submission.id,
        submittedAt: submission.submitted_at,
        status: 'pending'
      }
    });

  } catch (error) {
    console.error('Submit code error:', error);
    res.status(500).json({ message: 'Failed to submit code' });
  }
});

// Get match leaderboard/results
router.get('/matches/:matchId/results', async (req, res) => {
  try {
    const { matchId } = req.params;

    const resultsResult = await query(`
      SELECT 
        u.id, u.username, u.avatar_url, u.country,
        mp.final_score, mp.final_rank,
        ur.rating as initial_rating,
        COUNT(mr.id) as total_submissions,
        MAX(mr.score) as best_score,
        MIN(CASE WHEN mr.status = 'completed' AND mr.test_cases_passed = mr.test_cases_total 
            THEN mr.execution_time_ms END) as fastest_time
      FROM match_participants mp
      JOIN users u ON mp.user_id = u.id
      LEFT JOIN user_ratings ur ON u.id = ur.user_id
      LEFT JOIN match_runs mr ON mp.match_id = mr.match_id AND mp.user_id = mr.user_id
      WHERE mp.match_id = $1
      GROUP BY u.id, u.username, u.avatar_url, u.country, mp.final_score, mp.final_rank, ur.rating
      ORDER BY mp.final_rank NULLS LAST, mp.final_score DESC, fastest_time ASC
    `, [matchId]);

    res.json({
      results: resultsResult.rows
    });

  } catch (error) {
    console.error('Get match results error:', error);
    res.status(500).json({ message: 'Failed to fetch match results' });
  }
});

module.exports = router;