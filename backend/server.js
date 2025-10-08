import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import morgan from 'morgan';
import mongoose from 'mongoose';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';

const app = express();
app.use(cors());
app.use(express.json());
app.use(morgan('dev'));

const {
  PORT = 5000,
  MONGODB_URI,
  JWT_SECRET = 'bd5a3e0b8f9d4c7a2e1f0a9b8c7d6e5f4a3b2c1d0e9f8a7b6c5d4e3f2a1b0c9',
  JWT_EXPIRES_IN = '7d',
} = process.env;

// маленький хелпер, чтоб в логах не светить пароль
const mask = (u) => {
  try { const x = new URL(u); if (x.password) x.password = '***'; return x.toString(); }
  catch { return u; }
};

if (!MONGODB_URI) {
  console.error('❌ MONGODB_URI is missing in .env');
  process.exit(1);
}
console.log('🔌 MONGODB_URI =', mask(MONGODB_URI));

// ----- Модель пользователя -----
const userSchema = new mongoose.Schema(
  {
    name: { type: String, trim: true },
    email: { type: String, required: true, unique: true, lowercase: true, trim: true },
    passwordHash: { type: String, required: true },
    avatarUrl: String,
  },
  { timestamps: true }
);
const User = mongoose.model('User', userSchema);

const sign = (user) =>
  jwt.sign({ id: user._id, email: user.email }, JWT_SECRET, { expiresIn: JWT_EXPIRES_IN });

// Health
app.get('/', (_req, res) => res.json({ ok: true, name: 'Sezim API' }));
app.get('/api/health/ping', async (_req, res) => {
  try {
    const pong = await mongoose.connection.db.admin().ping();
    res.json({ api: true, db: pong?.ok === 1 });
  } catch (e) {
    res.status(500).json({ api: true, db: false, error: e.message });
  }
});

// Auth
app.post('/api/auth/register', async (req, res) => {
  try {
    const { name, email, password } = req.body || {};
    if (!email || !password) return res.status(400).json({ message: 'Missing fields' });
    if (await User.findOne({ email })) return res.status(409).json({ message: 'Email already used' });

    const passwordHash = await bcrypt.hash(password, 12);
    const user = await User.create({ name, email, passwordHash });

    res.status(201).json({
      token: sign(user),
      user: { id: user._id, name: user.name, email: user.email, avatarUrl: user.avatarUrl },
    });
  } catch (e) {
    console.error(e);
    res.status(500).json({ message: 'Server error' });
  }
});

app.post('/api/auth/login', async (req, res) => {
  try {
    const { email, password } = req.body || {};
    const user = await User.findOne({ email });
    if (!user) return res.status(401).json({ message: 'Invalid credentials' });

    const ok = await bcrypt.compare(password, user.passwordHash);
    if (!ok) return res.status(401).json({ message: 'Invalid credentials' });

    res.json({
      token: sign(user),
      user: { id: user._id, name: user.name, email: user.email, avatarUrl: user.avatarUrl },
    });
  } catch (e) {
    console.error(e);
    res.status(500).json({ message: 'Server error' });
  }
});

// Старт — сначала коннект к Mongo, потом listen
mongoose
  .connect(MONGODB_URI) // без устаревших опций
  .then(() => {
    console.log('✅ MongoDB connected');
    app.listen(PORT, () => console.log(`✅ API running on :${PORT}`));
  })
  .catch((e) => {
    console.error('❌ Mongo connect error:', e.message);
    process.exit(1);
  });
