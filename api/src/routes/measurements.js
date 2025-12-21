import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware } from '../auth.js';

export const measurementsRouter = Router({ mergeParams: true });

measurementsRouter.use(authMiddleware);

measurementsRouter.get('/', async (req, res) => {
  const deviceId = Number(req.params.deviceId);
  const limit = Math.min(Number(req.query.limit) || 5, 200);
  const offset = Number(req.query.offset) || 0;
  const { rows } = await query(
    `SELECT m.id, m.device_id, m.captured_at, m.value_num, mt.code as type_code, mt.unit
     FROM measurements m
     JOIN measurement_types mt ON mt.id = m.type_id
     WHERE m.device_id = $1
     ORDER BY m.captured_at DESC
     LIMIT $2 OFFSET $3`,
    [deviceId, limit, offset]
  );
  return res.json(rows);
});
