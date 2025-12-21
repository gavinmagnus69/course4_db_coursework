import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware } from '../auth.js';
import { broadcastEvent } from '../websocket.js';
import { logAudit } from '../audit.js';

export const commandsRouter = Router({ mergeParams: true });

commandsRouter.use(authMiddleware);

commandsRouter.get('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const limit = Math.min(Number(req.query.limit) || 5, 100);
  const offset = Number(req.query.offset) || 0;
  const { rows } = await query(
    `SELECT c.id, c.device_id, c.user_id, c.type_id, ct.code as type_code, c.params, c.status, c.queued_at, c.sent_at, c.finished_at
     FROM commands c
     JOIN command_types ct ON ct.id = c.type_id
     WHERE c.device_id = $1
     ORDER BY c.queued_at DESC
     LIMIT $2 OFFSET $3`,
    [deviceId, limit, offset]
  );
  return res.json(rows);
});

commandsRouter.post('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const { type_code = 'ping', params = {} } = req.body || {};
  const { rows: typeRows } = await query(
    'INSERT INTO command_types (code, name) VALUES ($1,$2) ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name RETURNING id',
    [type_code, type_code]
  );
  const typeId = typeRows[0].id;
  const { rows } = await query(
    `INSERT INTO commands (device_id, user_id, type_id, params, status)
     VALUES ($1,$2,$3,$4,'queued')
     RETURNING id, device_id, status, queued_at`,
    [deviceId, req.user.id, typeId, params]
  );
  const cmd = rows[0];
  broadcastEvent({ type: 'command_status', commandId: cmd.id, deviceId: deviceId, status: cmd.status });
  logAudit({ userId: req.user.id, action: 'send_command', objectType: 'command', objectId: cmd.id });
  return res.status(201).json(cmd);
});
