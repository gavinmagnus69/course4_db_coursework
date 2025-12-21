import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware } from '../auth.js';
import { logAudit } from '../audit.js';

export const tagsRouter = Router({ mergeParams: true });

tagsRouter.use(authMiddleware);

tagsRouter.get('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { rows } = await query(
    `SELECT t.id, t.name
     FROM device_tags dt
     JOIN tags t ON t.id = dt.tag_id
     WHERE dt.device_id = $1
     ORDER BY t.name`,
    [deviceId]
  );
  return res.json(rows);
});

tagsRouter.post('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { name } = req.body || {};
  if (!name) return res.status(400).json({ error: 'name is required' });
  const { rows: tagRows } = await query(
    `INSERT INTO tags (name) VALUES ($1)
     ON CONFLICT (name) DO UPDATE SET name = EXCLUDED.name
     RETURNING id, name`,
    [name]
  );
  const tagId = tagRows[0].id;
  await query(
    'INSERT INTO device_tags (device_id, tag_id) VALUES ($1,$2) ON CONFLICT DO NOTHING',
    [deviceId, tagId]
  );
  logAudit({ userId: req.user.id, action: 'update_config', objectType: 'device_tag', objectId: `${deviceId}:${tagId}` });
  return res.status(201).json({ id: tagId, name });
});
