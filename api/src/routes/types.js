import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware, requireRole } from '../auth.js';

export const typesRouter = Router();

typesRouter.use(authMiddleware, requireRole(['administrator']));

typesRouter.get('/command-types', async (_req, res) => {
  const { rows } = await query('SELECT id, code, name, description FROM command_types ORDER BY id DESC');
  return res.json(rows);
});

typesRouter.post('/command-types', async (req, res) => {
  const { code, name, description } = req.body || {};
  if (!code || !name) return res.status(400).json({ error: 'code and name are required' });
  const { rows } = await query(
    `INSERT INTO command_types (code, name, description)
     VALUES ($1,$2,$3)
     ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name, description = EXCLUDED.description
     RETURNING id, code, name, description`,
    [code, name, description || null]
  );
  return res.status(201).json(rows[0]);
});

typesRouter.get('/measurement-types', async (_req, res) => {
  const { rows } = await query('SELECT id, code, name, unit FROM measurement_types ORDER BY id DESC');
  return res.json(rows);
});

typesRouter.post('/measurement-types', async (req, res) => {
  const { code, name, unit } = req.body || {};
  if (!code || !name) return res.status(400).json({ error: 'code and name are required' });
  const { rows } = await query(
    `INSERT INTO measurement_types (code, name, unit)
     VALUES ($1,$2,$3)
     ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name, unit = EXCLUDED.unit
     RETURNING id, code, name, unit`,
    [code, name, unit || null]
  );
  return res.status(201).json(rows[0]);
});
