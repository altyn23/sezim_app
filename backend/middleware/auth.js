import jwt from 'jsonwebtoken';

const JWT_SECRET = process.env.JWT_SECRET || 'dev_secret';
export default function auth(req, res, next) {
  if (!JWT_SECRET) {
    console.error('JWT_SECRET is missing in .env');
    return res.status(500).json({ message: 'Server misconfigured' });
  }

  console.log('[AUTH] header:', req.headers.authorization);

  const h = req.headers.authorization || '';
  const token = h.startsWith('Bearer ') ? h.slice(7) : null;

  if (!token) return res.status(401).json({ message: 'No token' });

  try {
    req.user = jwt.verify(token, JWT_SECRET);
    return next();
  } catch (e) {
    console.error('auth error', e.message);
    return res.status(401).json({ message: 'Invalid token' });
  }
}