import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware } from '../auth.js';
import { logAudit } from '../audit.js';

export const visualsRouter = Router({ mergeParams: true });

visualsRouter.use(authMiddleware);

visualsRouter.get('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { rows } = await query(
    `SELECT id, device_id, vtype, uri, format, created_at, created_by
     FROM visuals
     WHERE device_id = $1
     ORDER BY created_at DESC
     LIMIT 20`,
    [deviceId]
  );
  return res.json(rows);
});

visualsRouter.post('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { vtype = 'model2d', uri, format } = req.body || {};
  if (!uri) return res.status(400).json({ error: 'uri is required' });
  const { rows } = await query(
    `INSERT INTO visuals (device_id, vtype, uri, format, created_by)
     VALUES ($1,$2,$3,$4,$5)
     RETURNING id, device_id, vtype, uri, format, created_at`,
    [deviceId, vtype, uri, format || null, req.user.id]
  );
  logAudit({ userId: req.user.id, action: 'upload_model', objectType: 'visual', objectId: rows[0].id });
  return res.status(201).json(rows[0]);
});
