import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware } from '../auth.js';
import { logAudit } from '../audit.js';

export const configsRouter = Router({ mergeParams: true });

configsRouter.use(authMiddleware);

configsRouter.get('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { rows } = await query(
    `SELECT id, device_id, version, is_active, config, created_by, created_at
     FROM device_configs
     WHERE device_id = $1
     ORDER BY version DESC
     LIMIT 20`,
    [deviceId]
  );
  return res.json(rows);
});

configsRouter.post('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { config } = req.body || {};
  if (!config) return res.status(400).json({ error: 'config is required' });
  const { rows: versionRows } = await query('SELECT COALESCE(MAX(version),0)+1 as next FROM device_configs WHERE device_id = $1', [
    deviceId
  ]);
  const version = versionRows[0].next;
  const { rows } = await query(
    `INSERT INTO device_configs (device_id, version, is_active, config, created_by)
     VALUES ($1,$2,false,$3,$4)
     RETURNING id, device_id, version, is_active, created_at`,
    [deviceId, version, config, req.user.id]
  );
  logAudit({ userId: req.user.id, action: 'update_config', objectType: 'device_config', objectId: rows[0].id });
  return res.status(201).json(rows[0]);
});
