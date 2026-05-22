import express from 'express';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import nodemailer from 'nodemailer';
import fs from 'fs';
import path from 'path';
import User from '../models/User.js';
import auth from '../middleware/auth.js';

const router = express.Router();
const uploadsRoot = path.resolve(process.cwd(), 'uploads');
const uploadsAvatarDir = path.join(uploadsRoot, 'avatars');
fs.mkdirSync(uploadsAvatarDir, { recursive: true });

const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';
const {
  SMTP_HOST = 'smtp.mail.ru',
  SMTP_PORT = '465',
  SMTP_USER,
  SMTP_PASS,
} = process.env;

function jwtSecret() {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error('JWT_SECRET is missing in .env');
  }
  return secret;
}

const sign = (user) =>
  jwt.sign(
    {
      id: user._id.toString(),
      email: user.email,
      role: user.role || 'client',
    },
    jwtSecret(),
    { expiresIn: JWT_EXPIRES_IN }
  );

function userPayload(user) {
  return {
    id: user._id,
    name: user.name || '',
    email: user.email || '',
    role: user.role || 'client',
    phone: user.phone || '',
    city: user.city || '',
    avatarUrl: user.avatarUrl || '',
    specialty: user.specialty || '',
    experienceYears: user.experienceYears || 0,
    about: user.about || '',
    certificates: Array.isArray(user.certificates) ? user.certificates : [],
  };
}

function baseUrl(req) {
  const configured = (process.env.PUBLIC_BASE_URL || '').trim();
  if (configured) return configured.replace(/\/+$/, '');
  return `${req.protocol}://${req.get('host')}`;
}

function avatarExt(mimeType) {
  const map = {
    'image/jpeg': '.jpg',
    'image/jpg': '.jpg',
    'image/png': '.png',
    'image/webp': '.webp',
  };
  return map[mimeType] || '.jpg';
}

function smtpTransporter() {
  if (!SMTP_USER || !SMTP_PASS) return null;
  return nodemailer.createTransport({
    host: SMTP_HOST,
    port: Number(SMTP_PORT),
    secure: Number(SMTP_PORT) === 465,
    auth: { user: SMTP_USER, pass: SMTP_PASS },
  });
}

async function sendResetEmail(email, code) {
  const transporter = smtpTransporter();
  if (!transporter) return false;
  await transporter.sendMail({
    from: SMTP_USER,
    to: email,
    subject: 'Sezim: құпиясөзді қалпына келтіру коды',
    text: [
      'Sezim аккаунты үшін құпиясөзді қалпына келтіру коды:',
      '',
      code,
      '',
      'Код 15 минут жарамды. Егер бұл сұрауды сіз жібермесеңіз, бұл хатты елемеңіз.',
    ].join('\n'),
  });
  return true;
}

// ✅ REGISTER
router.post('/auth/register', async (req, res) => {
  try {
    let {
      name,
      email,
      password,
      phone,
      city,
      avatarUrl,
      specialty,
      experienceYears,
      about,
      certificates,
    } = req.body || {};
    email = (email || '').toLowerCase().trim();

    if (!email || !password) return res.status(400).json({ message: 'Missing fields' });

    const exists = await User.findOne({ email }).lean();
    if (exists) return res.status(409).json({ message: 'Email already used' });

    const passwordHash = await bcrypt.hash(password, 12);

    const user = await User.create({
      name,
      email,
      passwordHash,
      role: 'client',
      phone: phone || '',
      city: city || '',
      avatarUrl: avatarUrl || '',
      specialty: specialty || '',
      experienceYears: Number.isFinite(Number(experienceYears)) ? Number(experienceYears) : 0,
      about: about || '',
      certificates: Array.isArray(certificates)
        ? certificates.map((x) => String(x).trim()).filter(Boolean)
        : [],
    });

    res.status(201).json({ token: sign(user), user: userPayload(user) });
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

    res.json({ token: sign(user), user: userPayload(user) });
  } catch (e) {
    console.error('Login error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

// ✅ ME
router.get('/user/me', auth, async (req, res) => {
  try {
    const user = await User.findById(req.user.id)
      .select('_id name email role phone city avatarUrl specialty experienceYears about certificates')
      .lean();

    if (!user) return res.status(404).json({ message: 'Not found' });

    res.json(userPayload(user));
  } catch (e) {
    console.error('Get user error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

// ✅ UPDATE PROFILE
router.patch('/user/me', auth, async (req, res) => {
  try {
    const payload = req.body || {};
    const patch = {};

    if (payload.currentPassword != null) {
      const user = await User.findById(req.user.id).select('passwordHash');
      if (!user) return res.status(404).json({ message: 'Not found' });
      const ok = await bcrypt.compare(String(payload.currentPassword || ''), user.passwordHash);
      if (!ok) return res.status(401).json({ message: 'Current password is incorrect' });
    }

    if (payload.name != null) patch.name = String(payload.name).trim();
    if (payload.email != null) {
      const email = String(payload.email).trim().toLowerCase();
      if (!email || !email.includes('@')) {
        return res.status(400).json({ message: 'Valid email is required' });
      }
      const existing = await User.findOne({ email, _id: { $ne: req.user.id } })
        .select('_id')
        .lean();
      if (existing) {
        return res.status(409).json({ message: 'Email already exists' });
      }
      patch.email = email;
    }
    if (payload.phone != null) patch.phone = String(payload.phone).trim();
    if (payload.city != null) patch.city = String(payload.city).trim();
    if (payload.avatarUrl != null) patch.avatarUrl = String(payload.avatarUrl).trim();
    if (payload.specialty != null) patch.specialty = String(payload.specialty).trim();
    if (payload.about != null) patch.about = String(payload.about).trim();
    if (payload.experienceYears != null) {
      const years = Number(payload.experienceYears);
      patch.experienceYears = Number.isFinite(years) && years >= 0 ? years : 0;
    }
    if (payload.certificates != null) {
      patch.certificates = Array.isArray(payload.certificates)
        ? payload.certificates.map((x) => String(x).trim()).filter(Boolean)
        : [];
    }

    const projection = '_id name email role phone city avatarUrl specialty experienceYears about certificates';
    const user = Object.keys(patch).length === 0
      ? await User.findById(req.user.id).select(projection).lean()
      : await User.findByIdAndUpdate(req.user.id, { $set: patch }, { new: true })
        .select(projection)
        .lean();

    if (!user) return res.status(404).json({ message: 'Not found' });

    res.json({ ok: true, user: userPayload(user) });
  } catch (e) {
    console.error('Patch user me error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

router.post('/user/me/avatar', auth, async (req, res) => {
  try {
    const { imageBase64, mimeType = 'image/jpeg' } = req.body || {};
    if (!imageBase64 || typeof imageBase64 !== 'string') {
      return res.status(400).json({ message: 'Image is required' });
    }

    const rawBase64 = imageBase64.includes(',') ? imageBase64.split(',').pop() : imageBase64;
    const buffer = Buffer.from(rawBase64 || '', 'base64');
    if (!buffer.length) {
      return res.status(400).json({ message: 'Image payload is empty' });
    }
    if (buffer.length > 5 * 1024 * 1024) {
      return res.status(400).json({ message: 'Image is too large (max 5MB)' });
    }

    const ext = avatarExt(String(mimeType || ''));
    const filename = `${req.user.id}-${Date.now()}${ext}`;
    fs.writeFileSync(path.join(uploadsAvatarDir, filename), buffer);
    const avatarUrl = `${baseUrl(req)}/uploads/avatars/${filename}`;

    const user = await User.findByIdAndUpdate(
      req.user.id,
      { $set: { avatarUrl } },
      { new: true }
    )
      .select('_id name email role phone city avatarUrl specialty experienceYears about certificates')
      .lean();

    if (!user) return res.status(404).json({ message: 'Not found' });
    res.json({ ok: true, user: userPayload(user), avatarUrl });
  } catch (e) {
    console.error('Upload avatar error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

router.patch('/user/me/password', auth, async (req, res) => {
  try {
    const currentPassword = String(req.body?.currentPassword || '');
    const newPassword = String(req.body?.newPassword || '');

    if (currentPassword.length < 1) {
      return res.status(400).json({ message: 'Current password is required' });
    }
    if (newPassword.length < 8) {
      return res.status(400).json({ message: 'New password must be at least 8 characters' });
    }

    const user = await User.findById(req.user.id);
    if (!user) return res.status(404).json({ message: 'Not found' });

    const ok = await bcrypt.compare(currentPassword, user.passwordHash);
    if (!ok) return res.status(401).json({ message: 'Current password is incorrect' });

    user.passwordHash = await bcrypt.hash(newPassword, 12);
    user.passwordChangedAt = new Date();
    user.passwordResetCodeHash = undefined;
    user.passwordResetExpiresAt = undefined;
    await user.save();

    res.json({ ok: true });
  } catch (e) {
    console.error('Change password error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

router.post('/auth/forgot-password', async (req, res) => {
  try {
    const email = String(req.body?.email || '').toLowerCase().trim();
    if (!email || !email.includes('@')) {
      return res.status(400).json({ message: 'Valid email is required' });
    }

    const user = await User.findOne({ email });
    const code = Math.floor(100000 + Math.random() * 900000).toString();

    if (user) {
      user.passwordResetCodeHash = await bcrypt.hash(code, 12);
      user.passwordResetExpiresAt = new Date(Date.now() + 15 * 60 * 1000);
      await user.save();
      await sendResetEmail(email, code);
    }

    res.json({ ok: true, message: 'If this email exists, a reset code was sent' });
  } catch (e) {
    console.error('Forgot password error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

router.post('/auth/reset-password', async (req, res) => {
  try {
    const email = String(req.body?.email || '').toLowerCase().trim();
    const code = String(req.body?.code || '').trim();
    const newPassword = String(req.body?.newPassword || '');

    if (!email || !code || newPassword.length < 8) {
      return res.status(400).json({ message: 'Email, code and new password are required' });
    }

    const user = await User.findOne({ email });
    if (!user || !user.passwordResetCodeHash || !user.passwordResetExpiresAt) {
      return res.status(400).json({ message: 'Invalid or expired reset code' });
    }

    if (user.passwordResetExpiresAt.getTime() < Date.now()) {
      return res.status(400).json({ message: 'Invalid or expired reset code' });
    }

    const ok = await bcrypt.compare(code, user.passwordResetCodeHash);
    if (!ok) return res.status(400).json({ message: 'Invalid or expired reset code' });

    user.passwordHash = await bcrypt.hash(newPassword, 12);
    user.passwordChangedAt = new Date();
    user.passwordResetCodeHash = undefined;
    user.passwordResetExpiresAt = undefined;
    await user.save();

    res.json({ ok: true });
  } catch (e) {
    console.error('Reset password error:', e);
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
      .select('_id name email phone city avatarUrl role specialty experienceYears about certificates')
      .sort({ name: 1 })
      .lean();

    res.json({ ok: true, items });
  } catch (e) {
    console.error('Get psychologists error:', e);
    res.status(500).json({ message: 'Server error' });
  }
});

export default router;
