import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { query } from './db.js';
import { config } from './config.js';

const TOKEN_EXPIRY = '12h';

export const hashPassword = async (password) => {
  const salt = await bcrypt.genSalt(10);
  return bcrypt.hash(password, salt);
};

export const verifyPassword = async (password, hash) => bcrypt.compare(password, hash);

export const createToken = (user) => {
  const payload = { id: user.id, login: user.login, role: user.role };
  return jwt.sign(payload, config.jwtSecret, { expiresIn: TOKEN_EXPIRY });
};

export const authMiddleware = async (req, res, next) => {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Unauthorized' });
  }
  const token = header.slice(7);
  try {
    const payload = jwt.verify(token, config.jwtSecret);
    const { rows } = await query('SELECT id, login, full_name, role, is_active FROM users WHERE id = $1', [payload.id]);
    if (!rows.length || rows[0].is_active === false) {
      return res.status(401).json({ error: 'Unauthorized' });
    }
    req.user = rows[0];
    return next();
  } catch (err) {
    return res.status(401).json({ error: 'Unauthorized' });
  }
};

export const requireRole = (roles) => (req, res, next) => {
  if (!req.user || !roles.includes(req.user.role)) {
    return res.status(403).json({ error: 'Forbidden' });
  }
  return next();
};
