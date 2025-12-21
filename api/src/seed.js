import { query } from './db.js';
import { hashPassword } from './auth.js';

const defaultAdmin = {
  login: process.env.ADMIN_LOGIN || 'admin',
  fullName: process.env.ADMIN_FULL_NAME || 'Default Admin',
  password: process.env.ADMIN_PASSWORD || 'admin1234'
};

const defaultTypes = {
  deviceType: { code: 'sensor', name: 'Demo Sensor' },
  commandTypes: [
    { code: 'reboot', name: 'Reboot device' },
    { code: 'sync_config', name: 'Sync config' },
    { code: 'ping', name: 'Ping' }
  ],
  measurementTypes: [
    { code: 'temp', name: 'Temperature', unit: 'C' },
    { code: 'battery', name: 'Battery', unit: '%' }
  ]
};

const ensureAdmin = async () => {
  const { rows } = await query('SELECT id FROM users WHERE login = $1', [defaultAdmin.login]);
  if (rows.length) return rows[0].id;
  const passwordHash = await hashPassword(defaultAdmin.password);
  const insert = await query(
    'INSERT INTO users (login, full_name, password_hash, role, is_active) VALUES ($1,$2,$3,$4,true) RETURNING id',
    [defaultAdmin.login, defaultAdmin.fullName, passwordHash, 'administrator']
  );
  return insert.rows[0].id;
};

const ensureDeviceTypeAndDevice = async (adminId) => {
  const { rows: typeRows } = await query(
    'INSERT INTO device_types (code, name) VALUES ($1,$2) ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name RETURNING id',
    [defaultTypes.deviceType.code, defaultTypes.deviceType.name]
  );
  const typeId = typeRows[0].id;
  const { rows: deviceRows } = await query(
    `INSERT INTO devices (name, type_id, serial_number, firmware_version, state, added_by_user_id)
     VALUES ($1,$2,$3,$4,$5,$6)
     ON CONFLICT (serial_number) DO UPDATE SET name = EXCLUDED.name
     RETURNING id`,
    ['Demo Device', typeId, 'SN-0001', '1.0.0', 'online', adminId]
  );
  return deviceRows[0].id;
};

const ensureCommandTypes = async () => {
  await Promise.all(
    defaultTypes.commandTypes.map((ct) =>
      query(
        'INSERT INTO command_types (code, name) VALUES ($1,$2) ON CONFLICT (code) DO NOTHING',
        [ct.code, ct.name]
      )
    )
  );
};

const ensureMeasurementTypes = async () => {
  await Promise.all(
    defaultTypes.measurementTypes.map((mt) =>
      query(
        'INSERT INTO measurement_types (code, name, unit) VALUES ($1,$2,$3) ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name, unit = EXCLUDED.unit',
        [mt.code, mt.name, mt.unit]
      )
    )
  );
};

export const runSeeds = async () => {
  const adminId = await ensureAdmin();
  const deviceId = await ensureDeviceTypeAndDevice(adminId);
  await ensureCommandTypes();
  await ensureMeasurementTypes();
  return { adminId, deviceId };
};
