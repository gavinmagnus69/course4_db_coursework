import { Router } from 'express';
import { query } from '../db.js';
import { authMiddleware, requireRole } from '../auth.js';
import { logAudit } from '../audit.js';

export const devicesRouter = Router();

devicesRouter.use(authMiddleware);

devicesRouter.get('/', async (req, res) => {
  const search = (req.query.search || '').toString().trim();
  const params = [];
  let where = '';
  if (search) {
    params.push(`%${search}%`);
    params.push(`%${search}%`);
    where = 'WHERE d.name ILIKE $1 OR dt.name ILIKE $2 OR dt.code ILIKE $2';
  }
  const sql = `
    SELECT d.id, d.name, d.serial_number, d.firmware_version, d.state, d.last_seen_at, dt.name as type_name, dt.code as type_code
    FROM devices d
    JOIN device_types dt ON dt.id = d.type_id
    ${where}
    ORDER BY d.id DESC`;
  const { rows } = await query(sql, params);
  return res.json(rows);
});

devicesRouter.post('/', requireRole(['administrator', 'operator']), async (req, res) => {
  const { name, type_code = 'sensor', serial_number, firmware_version } = req.body || {};
  if (!name) return res.status(400).json({ error: 'name is required' });
  // ensure device type exists
  const { rows: typeRows } = await query(
    'INSERT INTO device_types (code, name) VALUES ($1,$2) ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name RETURNING id',
    [type_code, type_code]
  );
  const typeId = typeRows[0].id;
  const { rows } = await query(
    `INSERT INTO devices (name, type_id, serial_number, firmware_version, added_by_user_id, state)
     VALUES ($1,$2,$3,$4,$5,'online') RETURNING *`,
    [name, typeId, serial_number, firmware_version, req.user.id]
  );
  logAudit({ userId: req.user.id, action: 'update_config', objectType: 'device', objectId: rows[0].id });
  return res.status(201).json(rows[0]);
});
