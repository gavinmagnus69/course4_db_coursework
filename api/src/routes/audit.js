import { Router } from 'express';
import { authMiddleware, requireRole } from '../auth.js';
import { query } from '../db.js';

export const auditRouter = Router();

auditRouter.use(authMiddleware, requireRole(['administrator']));

auditRouter.get('/', async (req, res) => {
  const limit = Math.min(Number(req.query.limit) || 50, 200);
  const offset = Number(req.query.offset) || 0;
  const { rows } = await query(
    `SELECT a.id, a.user_id, u.login as user_login, a.action, a.object_type, a.object_id, a.ts, a.details
     FROM audit_log a
     LEFT JOIN users u ON u.id = a.user_id
     ORDER BY a.ts DESC
     LIMIT $1 OFFSET $2`,
    [limit, offset]
  );
  return res.json(rows);
});
