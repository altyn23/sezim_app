import express from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import User from '../models/User.js';
import auth from '../middleware/auth.js';

const router = express.Router();

const JWT_SECRET = process.env.JWT_SECRET || 'dev_secret';
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';

const sign = (user) =>
  jwt.sign(
    {
      id: user._id.toString(),
      email: user.email,
      role: user.role || 'client',
    },
    JWT_SECRET,
    { expiresIn: JWT_EXPIRES_IN }
  );

// ✅ REGISTER
router.post('/auth/register', async (req, res) => {
  try {
    let { name, email, password, role, phone, city, avatarUrl } = req.body || {};
    email = (email || '').toLowerCase().trim();

    if (!email || !password) return res.status(400).json({ message: 'Missing fields' });

    const exists = await User.findOne({ email }).lean();
    if (exists) return res.status(409).json({ message: 'Email already used' });

    const passwordHash = await bcrypt.hash(password, 12);

    const user = await User.create({
      name,
      email,
      passwordHash,
      role: role || 'client',
      phone: phone || '',
      city: city || '',
      avatarUrl: avatarUrl || '',
    });

    res.status(201).json({
      token: sign(user),
      user: {
        id: user._id,
        name: user.name || '',
        email: user.email,
        role: user.role || 'client',
        phone: user.phone || '',
        city: user.city || '',
        avatarUrl: user.avatarUrl || '',
      },
    });
  } catch (e) {
    console.error('Register error:', e);
    if (e?.code === 11000) return res.status(409).json({ message: 'Email already used' });
    res.status(500).json({ message: 'Server error' });
  }
});

// ✅ LOGIN
router.post('/auth/login', async (req, res) => {
  try {
    let { email, password } = req.body || {};
    email = (email || '').toLowerCase().trim();

    if (!email || !password) return res.status(400).json({ message: 'Missing fields' });

    const user = await User.findOne({ email });
    if (!user) return res.status(401).json({ message: 'Invalid credentials' });

    const ok = await bcrypt.compare(password, user.passwordHash);
    if (!ok) return res.status(401).json({ message: 'Invalid credentials' });

    res.json({
      token: sign(user),
      user: {
        id: user._id,
        name: user.name || '',
        email: user.email,
        role: user.role || 'client',
        phone: user.phone || '',
        city: user.city || '',
        avatarUrl: user.avatarUrl || '',
      },
    });
  } catch (e) {
    console.error('Login error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

// ✅ ME
router.get('/user/me', auth, async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .select('_id name email role phone city avatarUrl')
      .lean();

    if (!user) return res.status(404).json({ message: 'Not found' });

    res.json({
      id: user._id,
      name: user.name || '',
      email: user.email || '',
      role: user.role || 'client',
      phone: user.phone || '',
      city: user.city || '',
      avatarUrl: user.avatarUrl || '',
    });
  } catch (e) {
    console.error('Get user error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

/**
 * ✅ GET /api/users/psychologists
 * Для клиента: список психологов для выбора
 */
router.get('/users/psychologists', async (_req, res) => {
  try {
    const items = await User.find({ role: 'psychologist' })
      .select('_id name email phone city avatarUrl role')
      .sort({ name: 1 })
      .lean();

    res.json({ ok: true, items });
  } catch (e) {
    console.error('Get psychologists error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

export default router;
