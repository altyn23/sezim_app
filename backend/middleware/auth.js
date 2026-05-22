import jwt from 'jsonwebtoken';

function getJwtSecret() {
  const secret = process.env.JWT_SECRET;
  if (!secret) {
    throw new Error('JWT_SECRET is missing in .env');
  }
  return secret;
}

function readBearerToken(req) {
  const raw =
    req.headers.authorization ||
    req.headers.Authorization ||
    req.headers['x-authorization'] ||
    '';
  const h = String(raw).trim();
  return h.startsWith('Bearer ') ? h.slice(7).trim() : '';
}

export default function auth(req, res, next) {
  let secret;
  try {
    secret = getJwtSecret();
  } catch (e) {
    console.error(e.message);
    return res.status(500).json({ message: 'Server misconfigured' });
  }

  const token = readBearerToken(req);
  if (!token) return res.status(401).json({ message: 'No token' });

  try {
    req.user = jwt.verify(token, secret);
    return next();
  } catch (e) {
    return res.status(401).json({ message: 'Invalid token' });
  }
}

export function optionalAuth(req, _res, next) {
  let secret;
  try {
    secret = getJwtSecret();
  } catch (_) {
    return next();
  }

  const token = readBearerToken(req);
  if (!token) return next();
  try {
    req.user = jwt.verify(token, secret);
  } catch (_) {
    req.user = null;
  }
  return next();
}
