import jwt from 'jsonwebtoken';

export const auth = (req, res, next) => {
  const raw =
    req.headers.authorization ||
    req.headers.Authorization ||
    req.headers['x-authorization'] ||
    '';

  const h = String(raw).trim();
  console.log('[AUTH] header:', h ? (h.startsWith('Bearer ') ? 'Bearer ***' : 'raw ***') : 'MISSING');
  
  const token = h.startsWith('Bearer ') ? h.slice(7).trim() : h;

  if (!token) return res.status(401).json({ message: 'No token' });

  try {
    const payload = jwt.verify(token, process.env.JWT_SECRET);
    req.user = payload;
    next();
  } catch (e) {
    return res.status(401).json({ message: 'Invalid token' });
  }
};