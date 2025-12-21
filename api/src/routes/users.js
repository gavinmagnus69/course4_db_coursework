import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware, requireRole, hashPassword } from '../auth.js';

export const usersRouter = Router();

usersRouter.use(authMiddleware, requireRole(['administrator']));

usersRouter.get('/', async (_req, res) => {
  const { rows } = await query('SELECT id, login, full_name, role, is_active, created_at FROM users ORDER BY created_at DESC');
  return res.json(rows);
});

usersRouter.patch('/:id', async (req, res) => {
  const userId = Number(req.params.id);
  const { full_name, role, is_active, password } = req.body || {};
  const updates = [];
  const values = [];
  let idx = 1;
  if (full_name) {
    updates.push(`full_name = $${idx++}`);
    values.push(full_name);
  }
  if (role) {
    updates.push(`role = $${idx++}`);
    values.push(role);
  }
  if (typeof is_active === 'boolean') {
    updates.push(`is_active = $${idx++}`);
    values.push(is_active);
  }
  if (password) {
    const hash = await hashPassword(password);
    updates.push(`password_hash = $${idx++}`);
    values.push(hash);
  }
  if (!updates.length) return res.status(400).json({ error: 'No fields to update' });
  values.push(userId);
  const sql = `UPDATE users SET ${updates.join(', ')} WHERE id = $${idx} RETURNING id, login, full_name, role, is_active`;
  const { rows } = await query(sql, values);
  return res.json(rows[0]);
});
