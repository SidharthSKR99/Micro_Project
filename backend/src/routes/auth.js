const express = require('express');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const { v4: uuidv4 } = require('uuid');
const { query, transaction } = require('../../config/database');
const { authenticateToken } = require('../middleware/auth');
const router = express.Router();

// Register new user
router.post('/register', async (req, res) => {
  try {
    const { username, email, password, firstName, lastName, country } = req.body;

    // Validate required fields
    if (!username || !email || !password) {
      return res.status(400).json({ message: 'Username, email, and password are required' });
    }

    // Check if user already exists
    const existingUser = await query(
      'SELECT id FROM users WHERE username = $1 OR email = $2',
      [username, email]
    );

    if (existingUser.rows.length > 0) {
      return res.status(409).json({ message: 'Username or email already exists' });
    }

    // Hash password
    const passwordHash = await bcrypt.hash(password, 12);

    // Create user within transaction
    const result = await transaction(async (client) => {
      // Insert user
      const userResult = await client.query(
        `INSERT INTO users (username, email, password_hash, first_name, last_name, country)
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING id, username, email, first_name, last_name, country, created_at`,
        [username, email, passwordHash, firstName, lastName, country]
      );

      const user = userResult.rows[0];

      // Create wallet for user
      await client.query(
        'INSERT INTO user_wallets (user_id) VALUES ($1)',
        [user.id]
      );

      // Create initial ratings for different match types
      const matchTypes = ['ranked', 'unranked', 'tournament'];
      for (const matchType of matchTypes) {
        await client.query(
          'INSERT INTO user_ratings (user_id, match_type) VALUES ($1, $2)',
          [user.id, matchType]
        );
      }

      return user;
    });

    // Generate JWT token
    const token = jwt.sign(
      { userId: result.id, username: result.username },
      process.env.JWT_SECRET,
      { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
    );

    res.status(201).json({
      message: 'User registered successfully',
      user: result,
      token
    });

  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ message: 'Registration failed' });
  }
});

// Login user
router.post('/login', async (req, res) => {
  try {
    const { username, password } = req.body;

    if (!username || !password) {
      return res.status(400).json({ message: 'Username and password are required' });
    }

    // Find user by username or email
    const userResult = await query(
      `SELECT id, username, email, password_hash, first_name, last_name, 
              avatar_url, is_active, last_login
       FROM users 
       WHERE (username = $1 OR email = $1) AND is_active = true`,
      [username]
    );

    if (userResult.rows.length === 0) {
      return res.status(401).json({ message: 'Invalid credentials' });
    }

    const user = userResult.rows[0];

    // Verify password
    const validPassword = await bcrypt.compare(password, user.password_hash);
    if (!validPassword) {
      return res.status(401).json({ message: 'Invalid credentials' });
    }

    // Update last login
    await query(
      'UPDATE users SET last_login = CURRENT_TIMESTAMP WHERE id = $1',
      [user.id]
    );

    // Generate JWT token
    const token = jwt.sign(
      { userId: user.id, username: user.username },
      process.env.JWT_SECRET,
      { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
    );

    // Remove sensitive data
    delete user.password_hash;

    res.json({
      message: 'Login successful',
      user,
      token
    });

  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ message: 'Login failed' });
  }
});

// Get current user profile
router.get('/profile', authenticateToken, async (req, res) => {
  try {
    const userResult = await query(
      `SELECT u.id, u.username, u.email, u.first_name, u.last_name, 
              u.avatar_url, u.bio, u.country, u.timezone, u.created_at, u.last_login,
              ur.rating, ur.rank_tier, ur.rank_division, ur.matches_played, 
              ur.matches_won, ur.win_rate, ur.current_streak,
              uw.balance, uw.total_earned, uw.total_spent
       FROM users u
       LEFT JOIN user_ratings ur ON u.id = ur.user_id AND ur.match_type = 'ranked'
       LEFT JOIN user_wallets uw ON u.id = uw.user_id
       WHERE u.id = $1`,
      [req.user.userId]
    );

    if (userResult.rows.length === 0) {
      return res.status(404).json({ message: 'User not found' });
    }

    res.json({ user: userResult.rows[0] });

  } catch (error) {
    console.error('Profile fetch error:', error);
    res.status(500).json({ message: 'Failed to fetch profile' });
  }
});

// Update user profile
router.put('/profile', authenticateToken, async (req, res) => {
  try {
    const { firstName, lastName, bio, country, timezone, avatarUrl } = req.body;

    const result = await query(
      `UPDATE users 
       SET first_name = $1, last_name = $2, bio = $3, country = $4, 
           timezone = $5, avatar_url = $6, updated_at = CURRENT_TIMESTAMP
       WHERE id = $7
       RETURNING id, username, email, first_name, last_name, bio, 
                 country, timezone, avatar_url, updated_at`,
      [firstName, lastName, bio, country, timezone, avatarUrl, req.user.userId]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ message: 'User not found' });
    }

    res.json({
      message: 'Profile updated successfully',
      user: result.rows[0]
    });

  } catch (error) {
    console.error('Profile update error:', error);
    res.status(500).json({ message: 'Failed to update profile' });
  }
});

// Change password
router.post('/change-password', authenticateToken, async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;

    if (!currentPassword || !newPassword) {
      return res.status(400).json({ message: 'Current and new passwords are required' });
    }

    // Get current password hash
    const userResult = await query(
      'SELECT password_hash FROM users WHERE id = $1',
      [req.user.userId]
    );

    if (userResult.rows.length === 0) {
      return res.status(404).json({ message: 'User not found' });
    }

    // Verify current password
    const validPassword = await bcrypt.compare(currentPassword, userResult.rows[0].password_hash);
    if (!validPassword) {
      return res.status(401).json({ message: 'Current password is incorrect' });
    }

    // Hash new password
    const newPasswordHash = await bcrypt.hash(newPassword, 12);

    // Update password
    await query(
      'UPDATE users SET password_hash = $1, updated_at = CURRENT_TIMESTAMP WHERE id = $2',
      [newPasswordHash, req.user.userId]
    );

    res.json({ message: 'Password changed successfully' });

  } catch (error) {
    console.error('Password change error:', error);
    res.status(500).json({ message: 'Failed to change password' });
  }
});

// Get user statistics
router.get('/stats', authenticateToken, async (req, res) => {
  try {
    const statsResult = await query(`
      SELECT 
        ur.match_type,
        ur.rating,
        ur.peak_rating,
        ur.rank_tier,
        ur.rank_division,
        ur.matches_played,
        ur.matches_won,
        ur.matches_lost,
        ur.win_rate,
        ur.current_streak,
        ur.best_streak,
        ur.last_match_at
      FROM user_ratings ur
      WHERE ur.user_id = $1
      ORDER BY 
        CASE ur.match_type 
          WHEN 'ranked' THEN 1
          WHEN 'unranked' THEN 2
          WHEN 'tournament' THEN 3
          ELSE 4
        END
    `, [req.user.userId]);

    const achievementsResult = await query(`
      SELECT 
        at.name,
        at.description,
        at.category,
        at.rarity,
        at.points_value,
        ua.is_unlocked,
        ua.unlocked_at,
        ua.progress
      FROM user_achievements ua
      JOIN achievement_types at ON ua.achievement_type_id = at.id
      WHERE ua.user_id = $1
      ORDER BY ua.is_unlocked DESC, at.points_value DESC
    `, [req.user.userId]);

    res.json({
      ratings: statsResult.rows,
      achievements: achievementsResult.rows
    });

  } catch (error) {
    console.error('Stats fetch error:', error);
    res.status(500).json({ message: 'Failed to fetch statistics' });
  }
});

// Logout (invalidate token)
router.post('/logout', authenticateToken, async (req, res) => {
  try {
    // In a production app, you might want to blacklist the token
    // For now, we'll just return success and let the client handle token removal
    res.json({ message: 'Logout successful' });
  } catch (error) {
    console.error('Logout error:', error);
    res.status(500).json({ message: 'Logout failed' });
  }
});

module.exports = router;