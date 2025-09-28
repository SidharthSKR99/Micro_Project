# CodeWar - Interactive Programming Competition Platform

**CodeWar** is a real-time programming competition platform that combines competitive coding with live spectating, betting, and social features. Think of it as **Codeforces + Twitch + eSports betting**, designed for academic and fullstack development purposes.

## 🚀 Features

### Core Functionality
- **Real-time Coding Battles**: 1v1, 1v1v1, and team-based programming competitions
- **Live Spectating**: Watch matches in real-time with live code updates and chat
- **Betting System**: Spectators can place bets on match outcomes
- **Rating System**: ELO-based ranking with tiers (Bronze → Grandmaster)
- **Problem Library**: Curated coding challenges with editorials
- **Learning Paths**: Structured courses for skill development

### Real-time Features (Socket.io)
- Live match updates and scoreboards
- Real-time chat (match-specific and global)
- Instant code execution results
- Live betting odds updates
- Spectator count and interactions

### Analytics & Gamification
- Performance metrics and analytics
- Achievement system with badges
- Skill progression tracking
- Rating history and statistics
- Community features (following, forums)

## 🛠 Tech Stack

### Frontend
- **React 18** with TypeScript
- **TailwindCSS** for styling
- **Monaco Editor** for code editing
- **Socket.io Client** for real-time features
- **React Router** for navigation
- **Axios** for API calls

### Backend
- **Node.js** with Express
- **Socket.io** for real-time communication
- **PostgreSQL** for database
- **JWT** for authentication
- **bcrypt** for password hashing
- **Helmet** & **CORS** for security

### Database (PostgreSQL)
7 comprehensive schemas:
- **Auth**: Users, sessions, authentication
- **Arena**: Matches, participants, submissions
- **Matchmaking**: Ratings, queues, skill tracking
- **Economy**: Wallets, transactions, betting
- **Analytics**: Performance metrics, statistics
- **Content**: Problems, editorials, learning paths
- **Community**: Chat, forums, social features

## 📁 Project Structure

```
MicroProject/
├── backend/                 # Node.js/Express API server
│   ├── src/
│   │   ├── routes/         # API endpoints
│   │   ├── middleware/     # Authentication, validation
│   │   ├── socket/         # Socket.io handlers
│   │   └── utils/          # Helper functions
│   ├── config/             # Database configuration
│   └── index.js            # Main server file
├── frontend/               # React application
│   ├── src/
│   │   ├── components/     # Reusable UI components
│   │   ├── pages/          # Main application pages
│   │   ├── hooks/          # Custom React hooks
│   │   ├── services/       # API and Socket services
│   │   └── utils/          # Helper functions
│   └── public/             # Static assets
├── database/               # Database schemas and migrations
│   ├── schemas/            # SQL schema files
│   ├── seeds/              # Sample data
│   └── migrations/         # Database migrations
└── docs/                   # Documentation
```

## 🚦 Getting Started

### Prerequisites

Ensure you have the following installed:
- **Node.js** (v16+)
- **PostgreSQL** (v13+)
- **npm** or **yarn**
- **Git**

### 1. Clone & Setup

```bash
# If you haven't already created the project:
# Clone or create the project directory
cd C:\Users\USER\Desktop\MicroProject
```

### 2. Database Setup

1. **Install PostgreSQL** and create a database:
```sql
CREATE DATABASE codewar_db;
CREATE USER codewar_app WITH PASSWORD 'your_secure_password';
GRANT ALL PRIVILEGES ON DATABASE codewar_db TO codewar_app;
```

2. **Run database initialization**:
```bash
cd database
# Using psql:
psql -U postgres -d codewar_db -f init_database.sql
```

### 3. Backend Setup

```bash
cd backend
npm install

# Create environment file from example
cp .env.example .env
# Edit .env with your database credentials and JWT secret
```

**Update `.env` file**:
```env
DB_HOST=localhost
DB_PORT=5432
DB_NAME=codewar_db
DB_USER=codewar_app
DB_PASSWORD=your_secure_password
JWT_SECRET=your_super_secret_jwt_key_change_this_in_production
```

**Start the backend server**:
```bash
npm run dev
# Server runs on http://localhost:5000
```

### 4. Frontend Setup

```bash
cd ../frontend
npm install

# Start the development server
npm start
# Frontend runs on http://localhost:3000
```

### 5. Verify Installation

1. **Backend Health Check**: Visit `http://localhost:5000/health`
2. **Frontend**: Visit `http://localhost:3000`
3. **Database**: Check that all tables were created successfully

## 📖 API Documentation

### Authentication Endpoints
- `POST /api/auth/register` - User registration
- `POST /api/auth/login` - User login
- `GET /api/auth/profile` - Get user profile
- `PUT /api/auth/profile` - Update profile

### Match Endpoints
- `GET /api/arena/matches` - List active matches
- `POST /api/arena/matches` - Create new match
- `POST /api/arena/matches/:id/join` - Join match
- `POST /api/arena/matches/:id/submit` - Submit code

### Real-time Events (Socket.io)
- `join_match` - Join match room
- `match_chat` - Send chat message
- `submission_update` - Code execution update
- `match_ready` - Mark ready status

## 🎮 Usage Examples

### Creating a Match
```javascript
const match = await api.post('/api/arena/matches', {
  title: 'Quick 1v1 Battle',
  problemId: 1,
  type: 'ranked',
  maxParticipants: 2,
  durationMinutes: 30
});
```

### Joining Real-time Features
```javascript
import io from 'socket.io-client';

const socket = io('http://localhost:5000', {
  auth: { token: userToken }
});

socket.emit('join_match', { matchId: 123 });
socket.on('match_state', (data) => {
  // Handle match updates
});
```

### Placing Bets
```javascript
const bet = await api.post('/api/economy/bets', {
  matchId: 123,
  amount: 10.00,
  predictedOutcome: 'user_456_wins'
});
```

## 🏗 Development

### Adding New Features

1. **Database Changes**: Add migrations in `database/migrations/`
2. **Backend APIs**: Create routes in `backend/src/routes/`
3. **Real-time Features**: Update Socket.io handlers
4. **Frontend Components**: Add React components in `frontend/src/`

### Code Execution Integration

The platform includes a simulated code execution system. For production:

1. **Integrate Judge Systems**: Connect to online judges (HackerRank API, etc.)
2. **Docker Sandbox**: Implement secure code execution
3. **Language Support**: Add compilers/interpreters for multiple languages

### Security Considerations

- **JWT Tokens**: Implement token rotation and blacklisting
- **Rate Limiting**: Configure appropriate limits for APIs
- **Input Validation**: Validate all user inputs
- **SQL Injection**: Use parameterized queries (already implemented)
- **Code Execution**: Sandbox user code execution

## 🚀 Deployment

### Production Setup

1. **Environment Variables**:
```env
NODE_ENV=production
DB_SSL=true
JWT_SECRET=very_secure_production_secret
FRONTEND_URL=https://your-domain.com
```

2. **Database**:
- Use connection pooling
- Enable SSL connections
- Set up automated backups

3. **Backend Deployment** (e.g., Heroku, AWS):
```bash
# Build and deploy
npm run build
npm start
```

4. **Frontend Deployment** (e.g., Netlify, Vercel):
```bash
cd frontend
npm run build
# Deploy build/ directory
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch: `git checkout -b feature/amazing-feature`
3. Commit changes: `git commit -m 'Add amazing feature'`
4. Push to branch: `git push origin feature/amazing-feature`
5. Open Pull Request

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🎯 Roadmap

### Phase 1 (Current)
- ✅ Core platform structure
- ✅ Authentication system
- ✅ Match creation and joining
- ✅ Real-time features
- ✅ Basic betting system

### Phase 2 (Next)
- [ ] Advanced code execution
- [ ] Tournament system
- [ ] Mobile app (React Native)
- [ ] Advanced analytics
- [ ] Social features expansion

### Phase 3 (Future)
- [ ] AI-powered problem recommendations
- [ ] Video streaming integration
- [ ] Cryptocurrency integration
- [ ] Multi-language support
- [ ] Advanced anti-cheat system

## ⚡ Performance

- **Database**: Optimized with indexes and views
- **Real-time**: Efficient Socket.io room management
- **Caching**: Ready for Redis integration
- **CDN Ready**: Static assets optimized for CDN

## 🐛 Troubleshooting

### Common Issues

1. **Database Connection Failed**
   - Verify PostgreSQL is running
   - Check credentials in `.env`
   - Ensure database exists

2. **Socket.io Connection Issues**
   - Check CORS configuration
   - Verify JWT token is valid
   - Check firewall settings

3. **Build Errors**
   - Delete `node_modules` and reinstall
   - Check Node.js version compatibility
   - Verify all dependencies are installed

## 📞 Support

For questions and support:
- Create an issue on GitHub
- Check the documentation in `/docs`
- Review the database schema in `/database/schemas`

---

**Built with ❤️ for the coding community**

*This is an academic/learning project demonstrating full-stack development with real-time features, complex database design, and modern web technologies.*