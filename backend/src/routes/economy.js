const express = require('express');
const { query, transaction } = require('../../config/database');
const { authenticateToken } = require('../middleware/auth');
const router = express.Router();

// Get user wallet
router.get('/wallet', authenticateToken, async (req, res) => {
  try {
    const walletResult = await query(
      'SELECT * FROM user_wallets WHERE user_id = $1',
      [req.user.userId]
    );

    if (walletResult.rows.length === 0) {
      return res.status(404).json({ message: 'Wallet not found' });
    }

    res.json({ wallet: walletResult.rows[0] });

  } catch (error) {
    console.error('Get wallet error:', error);
    res.status(500).json({ message: 'Failed to fetch wallet' });
  }
});

// Get transaction history
router.get('/transactions', authenticateToken, async (req, res) => {
  try {
    const { limit = 20, offset = 0, type } = req.query;

    let whereClause = 'WHERE user_id = $1';
    const params = [req.user.userId];
    let paramIndex = 2;

    if (type) {
      whereClause += ` AND type = $${paramIndex}`;
      params.push(type);
      paramIndex++;
    }

    const transactionsResult = await query(`
      SELECT * FROM transactions 
      ${whereClause}
      ORDER BY created_at DESC
      LIMIT $${paramIndex} OFFSET $${paramIndex + 1}
    `, [...params, limit, offset]);

    res.json({
      transactions: transactionsResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: transactionsResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get transactions error:', error);
    res.status(500).json({ message: 'Failed to fetch transactions' });
  }
});

// Place a bet on a match
router.post('/bets', authenticateToken, async (req, res) => {
  try {
    const { matchId, marketId, amount, predictedOutcome } = req.body;

    if (!matchId || !amount || !predictedOutcome) {
      return res.status(400).json({ message: 'Match ID, amount, and predicted outcome are required' });
    }

    const result = await transaction(async (client) => {
      // Get match and market details
      const matchResult = await client.query(
        'SELECT * FROM matches WHERE id = $1 AND betting_enabled = true',
        [matchId]
      );

      if (matchResult.rows.length === 0) {
        throw new Error('Match not found or betting disabled');
      }

      const match = matchResult.rows[0];

      if (match.status !== 'waiting') {
        throw new Error('Betting is closed for this match');
      }

      // Check wallet balance
      const walletResult = await client.query(
        'SELECT balance FROM user_wallets WHERE user_id = $1',
        [req.user.userId]
      );

      if (walletResult.rows.length === 0 || walletResult.rows[0].balance < amount) {
        throw new Error('Insufficient balance');
      }

      // Get or create betting market
      let market;
      if (marketId) {
        const marketResult = await client.query(
          'SELECT * FROM betting_markets WHERE id = $1 AND match_id = $2',
          [marketId, matchId]
        );
        if (marketResult.rows.length === 0) {
          throw new Error('Betting market not found');
        }
        market = marketResult.rows[0];
      } else {
        // Create default winner market
        const marketResult = await client.query(`
          INSERT INTO betting_markets (match_id, market_type, title, description, odds)
          VALUES ($1, 'winner', 'Match Winner', 'Bet on who will win the match', '{"win": 1.8, "lose": 2.0}')
          ON CONFLICT DO NOTHING
          RETURNING *
        `, [matchId]);
        market = marketResult.rows[0];
      }

      // Calculate odds and potential payout (simplified)
      const odds = 1.8; // Simplified odds calculation
      const potentialPayout = amount * odds;

      // Deduct from wallet
      await client.query(
        'UPDATE user_wallets SET balance = balance - $1, frozen_balance = frozen_balance + $1 WHERE user_id = $2',
        [amount, req.user.userId]
      );

      // Place bet
      const betResult = await client.query(`
        INSERT INTO user_bets (user_id, match_id, market_id, amount, odds, predicted_outcome, potential_payout)
        VALUES ($1, $2, $3, $4, $5, $6, $7)
        RETURNING *
      `, [req.user.userId, matchId, market.id, amount, odds, predictedOutcome, potentialPayout]);

      // Record transaction
      await client.query(`
        INSERT INTO transactions (user_id, type, amount, balance_before, reference_type, reference_id, description)
        VALUES ($1, 'bet_placed', $2, $3, 'bet', $4, 'Bet placed on match: ' || $5)
      `, [req.user.userId, -amount, walletResult.rows[0].balance, betResult.rows[0].id, match.title]);

      return betResult.rows[0];
    });

    res.status(201).json({
      message: 'Bet placed successfully',
      bet: result
    });

  } catch (error) {
    console.error('Place bet error:', error);
    const statusCode = ['Insufficient balance', 'Match not found or betting disabled'].includes(error.message) ? 400 : 500;
    res.status(statusCode).json({ message: error.message });
  }
});

// Get user's active bets
router.get('/bets', authenticateToken, async (req, res) => {
  try {
    const { status = 'active', limit = 20, offset = 0 } = req.query;

    const betsResult = await query(`
      SELECT 
        ub.*,
        m.title as match_title, m.status as match_status,
        bm.title as market_title, bm.market_type
      FROM user_bets ub
      JOIN matches m ON ub.match_id = m.id
      JOIN betting_markets bm ON ub.market_id = bm.id
      WHERE ub.user_id = $1 AND ub.status = $2
      ORDER BY ub.placed_at DESC
      LIMIT $3 OFFSET $4
    `, [req.user.userId, status, limit, offset]);

    res.json({
      bets: betsResult.rows,
      pagination: {
        limit: parseInt(limit),
        offset: parseInt(offset),
        hasMore: betsResult.rows.length === parseInt(limit)
      }
    });

  } catch (error) {
    console.error('Get bets error:', error);
    res.status(500).json({ message: 'Failed to fetch bets' });
  }
});

// Get betting markets for a match
router.get('/matches/:matchId/markets', async (req, res) => {
  try {
    const { matchId } = req.params;

    const marketsResult = await query(`
      SELECT 
        bm.*,
        COUNT(ub.id) as total_bets,
        SUM(ub.amount) as total_volume
      FROM betting_markets bm
      LEFT JOIN user_bets ub ON bm.id = ub.market_id
      WHERE bm.match_id = $1 AND bm.is_active = true
      GROUP BY bm.id
      ORDER BY bm.created_at
    `, [matchId]);

    res.json({
      markets: marketsResult.rows
    });

  } catch (error) {
    console.error('Get betting markets error:', error);
    res.status(500).json({ message: 'Failed to fetch betting markets' });
  }
});

module.exports = router;