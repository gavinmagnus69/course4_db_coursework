import { Router } from 'express';
import { query } from '../db.js';
import { verifyPassword, createToken, hashPassword } from '../auth.js';
import { authMiddleware } from '../auth.js';
import { logAudit } from '../audit.js';

export const authRouter = Router();

authRouter.post('/login', async (req, res) => {
  const { login, password } = req.body || {};
  if (!login || !password) {
    return res.status(400).json({ error: 'login and password are required' });
  }
  const { rows } = await query('SELECT * FROM users WHERE login = $1', [login]);
  if (!rows.length) return res.status(401).json({ error: 'Invalid credentials' });
  const user = rows[0];
  const ok = await verifyPassword(password, user.password_hash);
  if (!ok || user.is_active === false) return res.status(401).json({ error: 'Invalid credentials' });
  const token = createToken(user);
  logAudit({ userId: user.id, action: 'login', objectType: 'user', objectId: user.id });
  return res.json({ token, user: { id: user.id, login: user.login, role: user.role, full_name: user.full_name } });
});

// helper to create users (admin route) but keep here for simplicity
authRouter.post('/register', authMiddleware, async (req, res) => {
  if (req.user.role !== 'administrator') return res.status(403).json({ error: 'Forbidden' });
  const { login, password, full_name, role = 'operator' } = req.body || {};
  if (!login || !password || !full_name) {
    return res.status(400).json({ error: 'login, password, full_name required' });
  }
  const passwordHash = await hashPassword(password);
  try {
    const { rows } = await query(
      'INSERT INTO users (login, full_name, password_hash, role) VALUES ($1,$2,$3,$4) RETURNING id, login, full_name, role',
      [login, full_name, passwordHash, role]
    );
    return res.status(201).json(rows[0]);
  } catch (err) {
    return res.status(400).json({ error: 'Could not create user', detail: err.message });
  }
});

authRouter.get('/me', authMiddleware, (req, res) => {
  return res.json({ user: req.user });
});
