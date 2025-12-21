import { query } from './db.js';

export const logAudit = async ({ userId, action, objectType, objectId, details }) => {
  try {
    await query(
      'INSERT INTO audit_log (user_id, action, object_type, object_id, details) VALUES ($1,$2,$3,$4,$5)',
      [userId || null, action, objectType || null, objectId ? String(objectId) : null, details || null]
    );
  } catch (err) {
    // eslint-disable-next-line no-console
    console.error('Failed to write audit log', err);
  }
};
