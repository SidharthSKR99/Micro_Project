const jwt = require('jsonwebtoken');
const { query } = require('../../config/database');

// Store active connections
const activeConnections = new Map();
const matchRooms = new Map();

// Authenticate socket connections
const authenticateSocket = async (socket, next) => {
  try {
    const token = socket.handshake.auth.token;
    
    if (!token) {
      return next(new Error('Authentication error'));
    }

    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    
    // Verify user exists and is active
    const userResult = await query(
      'SELECT id, username, is_active FROM users WHERE id = $1',
      [decoded.userId]
    );

    if (userResult.rows.length === 0 || !userResult.rows[0].is_active) {
      return next(new Error('Authentication error'));
    }

    socket.userId = decoded.userId;
    socket.username = decoded.username;
    next();
  } catch (error) {
    next(new Error('Authentication error'));
  }
};

const socketHandler = (io) => {
  // Authentication middleware
  io.use(authenticateSocket);

  io.on('connection', (socket) => {
    console.log(`User ${socket.username} connected (${socket.id})`);
    
    // Store active connection
    activeConnections.set(socket.userId, {
      socketId: socket.id,
      username: socket.username,
      connectedAt: new Date()
    });

    // Join user to their personal room for notifications
    socket.join(`user_${socket.userId}`);

    // Handle joining match room
    socket.on('join_match', async (data) => {
      try {
        const { matchId } = data;

        // Verify user is a participant or spectator
        const participantResult = await query(`
          SELECT mp.user_id, mp.is_spectator, m.status
          FROM match_participants mp
          JOIN matches m ON mp.match_id = m.id
          WHERE mp.match_id = $1 AND mp.user_id = $2
        `, [matchId, socket.userId]);

        if (participantResult.rows.length === 0) {
          // Not a participant, add as spectator if match allows
          const matchResult = await query(
            'SELECT spectator_mode FROM matches WHERE id = $1',
            [matchId]
          );

          if (matchResult.rows.length === 0 || !matchResult.rows[0].spectator_mode) {
            return socket.emit('error', { message: 'Cannot join this match' });
          }

          // Add as spectator
          await query(`
            INSERT INTO match_spectators (match_id, user_id)
            VALUES ($1, $2)
            ON CONFLICT (match_id, user_id) DO UPDATE SET
              is_active = true, left_at = NULL
          `, [matchId, socket.userId]);
        }

        socket.join(`match_${matchId}`);
        
        // Track active participants in match
        if (!matchRooms.has(matchId)) {
          matchRooms.set(matchId, new Set());
        }
        matchRooms.get(matchId).add(socket.userId);

        // Notify others about user joining
        socket.to(`match_${matchId}`).emit('user_joined_match', {
          userId: socket.userId,
          username: socket.username,
          timestamp: new Date()
        });

        // Send match state to newly joined user
        const matchState = await getMatchState(matchId);
        socket.emit('match_state', matchState);

        socket.emit('joined_match', { matchId });

      } catch (error) {
        console.error('Join match error:', error);
        socket.emit('error', { message: 'Failed to join match' });
      }
    });

    // Handle leaving match room
    socket.on('leave_match', async (data) => {
      try {
        const { matchId } = data;

        socket.leave(`match_${matchId}`);
        
        // Remove from active participants
        if (matchRooms.has(matchId)) {
          matchRooms.get(matchId).delete(socket.userId);
        }

        // Update spectator status if applicable
        await query(
          'UPDATE match_spectators SET is_active = false, left_at = CURRENT_TIMESTAMP WHERE match_id = $1 AND user_id = $2',
          [matchId, socket.userId]
        );

        // Notify others about user leaving
        socket.to(`match_${matchId}`).emit('user_left_match', {
          userId: socket.userId,
          username: socket.username,
          timestamp: new Date()
        });

        socket.emit('left_match', { matchId });

      } catch (error) {
        console.error('Leave match error:', error);
        socket.emit('error', { message: 'Failed to leave match' });
      }
    });

    // Handle match chat messages
    socket.on('match_chat', async (data) => {
      try {
        const { matchId, message, messageType = 'chat' } = data;

        if (!message || message.trim().length === 0) {
          return socket.emit('error', { message: 'Message cannot be empty' });
        }

        // Verify user is in the match
        const rooms = Array.from(socket.rooms);
        if (!rooms.includes(`match_${matchId}`)) {
          return socket.emit('error', { message: 'Not in this match' });
        }

        // Save message to database
        const messageResult = await query(`
          INSERT INTO match_chat (match_id, user_id, message, message_type)
          VALUES ($1, $2, $3, $4)
          RETURNING id, created_at
        `, [matchId, socket.userId, message.trim(), messageType]);

        const chatMessage = {
          id: messageResult.rows[0].id,
          matchId: parseInt(matchId),
          userId: socket.userId,
          username: socket.username,
          message: message.trim(),
          messageType,
          createdAt: messageResult.rows[0].created_at
        };

        // Broadcast to all users in the match
        io.to(`match_${matchId}`).emit('match_chat_message', chatMessage);

      } catch (error) {
        console.error('Match chat error:', error);
        socket.emit('error', { message: 'Failed to send message' });
      }
    });

    // Handle code submission status updates
    socket.on('submission_update', async (data) => {
      try {
        const { matchId, submissionId, status, results } = data;

        // Verify submission belongs to user
        const submissionResult = await query(
          'SELECT * FROM match_runs WHERE id = $1 AND user_id = $2 AND match_id = $3',
          [submissionId, socket.userId, matchId]
        );

        if (submissionResult.rows.length === 0) {
          return socket.emit('error', { message: 'Submission not found' });
        }

        // Broadcast submission update to match participants
        socket.to(`match_${matchId}`).emit('submission_status', {
          userId: socket.userId,
          username: socket.username,
          submissionId,
          status,
          results,
          timestamp: new Date()
        });

      } catch (error) {
        console.error('Submission update error:', error);
        socket.emit('error', { message: 'Failed to update submission' });
      }
    });

    // Handle match ready status
    socket.on('match_ready', async (data) => {
      try {
        const { matchId, isReady } = data;

        // Update ready status
        await query(
          'UPDATE match_participants SET is_ready = $1 WHERE match_id = $2 AND user_id = $3',
          [isReady, matchId, socket.userId]
        );

        // Broadcast ready status update
        io.to(`match_${matchId}`).emit('participant_ready', {
          userId: socket.userId,
          username: socket.username,
          isReady,
          timestamp: new Date()
        });

        // Check if all participants are ready
        const readyResult = await query(`
          SELECT 
            COUNT(*) as total_participants,
            COUNT(CASE WHEN is_ready = true THEN 1 END) as ready_participants
          FROM match_participants
          WHERE match_id = $1
        `, [matchId]);

        const { total_participants, ready_participants } = readyResult.rows[0];
        
        if (parseInt(ready_participants) === parseInt(total_participants) && total_participants >= 2) {
          // All participants ready - start match countdown
          io.to(`match_${matchId}`).emit('match_starting', {
            countdown: 10, // 10 second countdown
            timestamp: new Date()
          });

          // Start match after countdown
          setTimeout(async () => {
            try {
              await query(
                'UPDATE matches SET status = $1, started_at = CURRENT_TIMESTAMP WHERE id = $2',
                ['active', matchId]
              );

              io.to(`match_${matchId}`).emit('match_started', {
                matchId: parseInt(matchId),
                timestamp: new Date()
              });
            } catch (error) {
              console.error('Failed to start match:', error);
            }
          }, 10000);
        }

      } catch (error) {
        console.error('Match ready error:', error);
        socket.emit('error', { message: 'Failed to update ready status' });
      }
    });

    // Handle global chat
    socket.on('global_chat', async (data) => {
      try {
        const { roomId, message } = data;

        if (!message || message.trim().length === 0) {
          return socket.emit('error', { message: 'Message cannot be empty' });
        }

        // Verify user can access this chat room
        const roomResult = await query(
          'SELECT * FROM chat_rooms WHERE id = $1 AND is_active = true',
          [roomId]
        );

        if (roomResult.rows.length === 0) {
          return socket.emit('error', { message: 'Chat room not found' });
        }

        // Save message
        const messageResult = await query(`
          INSERT INTO chat_messages (room_id, user_id, username, message)
          VALUES ($1, $2, $3, $4)
          RETURNING id, created_at
        `, [roomId, socket.userId, socket.username, message.trim()]);

        const chatMessage = {
          id: messageResult.rows[0].id,
          roomId: parseInt(roomId),
          userId: socket.userId,
          username: socket.username,
          message: message.trim(),
          createdAt: messageResult.rows[0].created_at
        };

        // Broadcast to all users in the room
        io.to(`chat_${roomId}`).emit('chat_message', chatMessage);

      } catch (error) {
        console.error('Global chat error:', error);
        socket.emit('error', { message: 'Failed to send message' });
      }
    });

    // Handle joining chat room
    socket.on('join_chat_room', async (data) => {
      try {
        const { roomId } = data;

        // Verify room exists and user can access
        const roomResult = await query(
          'SELECT * FROM chat_rooms WHERE id = $1 AND is_active = true',
          [roomId]
        );

        if (roomResult.rows.length === 0) {
          return socket.emit('error', { message: 'Chat room not found' });
        }

        socket.join(`chat_${roomId}`);
        socket.emit('joined_chat_room', { roomId });

      } catch (error) {
        console.error('Join chat room error:', error);
        socket.emit('error', { message: 'Failed to join chat room' });
      }
    });

    // Handle leaving chat room
    socket.on('leave_chat_room', (data) => {
      const { roomId } = data;
      socket.leave(`chat_${roomId}`);
      socket.emit('left_chat_room', { roomId });
    });

    // Handle disconnect
    socket.on('disconnect', async () => {
      console.log(`User ${socket.username} disconnected`);
      
      // Clean up active connection
      activeConnections.delete(socket.userId);
      
      // Remove from match rooms
      for (const [matchId, participants] of matchRooms.entries()) {
        if (participants.has(socket.userId)) {
          participants.delete(socket.userId);
          
          // Update spectator status
          try {
            await query(
              'UPDATE match_spectators SET is_active = false, left_at = CURRENT_TIMESTAMP WHERE user_id = $1 AND is_active = true',
              [socket.userId]
            );
          } catch (error) {
            console.error('Error updating spectator status on disconnect:', error);
          }
          
          // Notify match participants
          socket.to(`match_${matchId}`).emit('user_left_match', {
            userId: socket.userId,
            username: socket.username,
            timestamp: new Date()
          });
        }
      }
    });
  });

  return io;
};

// Helper function to get current match state
async function getMatchState(matchId) {
  try {
    const matchResult = await query(
      'SELECT * FROM matches WHERE id = $1',
      [matchId]
    );

    if (matchResult.rows.length === 0) {
      return null;
    }

    const match = matchResult.rows[0];

    const participantsResult = await query(`
      SELECT 
        u.id, u.username, u.avatar_url,
        mp.is_ready, mp.final_score, mp.final_rank
      FROM match_participants mp
      JOIN users u ON mp.user_id = u.id
      WHERE mp.match_id = $1
      ORDER BY mp.joined_at
    `, [matchId]);

    const activeUsers = matchRooms.get(matchId) ? Array.from(matchRooms.get(matchId)) : [];

    return {
      match,
      participants: participantsResult.rows,
      activeUsers,
      timestamp: new Date()
    };
  } catch (error) {
    console.error('Error getting match state:', error);
    return null;
  }
}

// Function to send notification to user
function sendNotificationToUser(userId, notification) {
  const io = require('../../index').io;
  io.to(`user_${userId}`).emit('notification', notification);
}

// Function to broadcast to match
function broadcastToMatch(matchId, event, data) {
  const io = require('../../index').io;
  io.to(`match_${matchId}`).emit(event, data);
}

module.exports = socketHandler;