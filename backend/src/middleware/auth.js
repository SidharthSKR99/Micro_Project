const jwt = require('jsonwebtoken');
const { query } = require('../../config/database');

// Middleware to verify JWT token
const authenticateToken = async (req, res, next) => {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1]; // Bearer TOKEN

  if (!token) {
    return res.status(401).json({ message: 'Access token required' });
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    
    // Verify user still exists and is active
    const userResult = await query(
      'SELECT id, username, is_active FROM users WHERE id = $1',
      [decoded.userId]
    );

    if (userResult.rows.length === 0 || !userResult.rows[0].is_active) {
      return res.status(401).json({ message: 'Invalid or expired token' });
    }

    req.user = {
      userId: decoded.userId,
      username: decoded.username
    };

    next();
  } catch (error) {
    console.error('Token verification error:', error);
    return res.status(403).json({ message: 'Invalid token' });
  }
};

// Middleware to check if user is an admin
const requireAdmin = async (req, res, next) => {
  try {
    const userResult = await query(
      'SELECT role FROM users WHERE id = $1',
      [req.user.userId]
    );

    if (userResult.rows.length === 0 || userResult.rows[0].role !== 'admin') {
      return res.status(403).json({ message: 'Admin access required' });
    }

    next();
  } catch (error) {
    console.error('Admin check error:', error);
    return res.status(500).json({ message: 'Authorization check failed' });
  }
};

// Middleware to check if user is a moderator or admin
const requireModerator = async (req, res, next) => {
  try {
    const userResult = await query(
      'SELECT role FROM users WHERE id = $1',
      [req.user.userId]
    );

    if (userResult.rows.length === 0 || !['admin', 'moderator'].includes(userResult.rows[0].role)) {
      return res.status(403).json({ message: 'Moderator access required' });
    }

    next();
  } catch (error) {
    console.error('Moderator check error:', error);
    return res.status(500).json({ message: 'Authorization check failed' });
  }
};

// Optional authentication - sets user if token is provided but doesn't fail if not
const optionalAuth = async (req, res, next) => {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1];

  if (!token) {
    return next(); // No token provided, continue without user
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    
    const userResult = await query(
      'SELECT id, username, is_active FROM users WHERE id = $1',
      [decoded.userId]
    );

    if (userResult.rows.length > 0 && userResult.rows[0].is_active) {
      req.user = {
        userId: decoded.userId,
        username: decoded.username
      };
    }
  } catch (error) {
    // Invalid token, but we don't fail - just continue without user
    console.log('Optional auth failed:', error.message);
  }

  next();
};

module.exports = {
  authenticateToken,
  requireAdmin,
  requireModerator,
  optionalAuth
};