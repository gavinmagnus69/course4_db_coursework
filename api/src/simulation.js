import { query } from './db.js';
import { broadcastEvent } from './websocket.js';
import { config } from './config.js';

const rand = (min, max) => Math.random() * (max - min) + min;

const generateMeasurementValue = (code) => {
  switch (code) {
    case 'temp':
      return rand(18, 32);
    case 'battery':
      return rand(50, 100);
    default:
      return rand(0, 10);
  }
};

const updateCommandStatuses = async () => {
  const sent = await query(
    "UPDATE commands SET status = 'sent', sent_at = NOW() WHERE status = 'queued' RETURNING id, device_id, status, type_id"
  );
  sent.rows.forEach((row) =>
    broadcastEvent({ type: 'command_status', commandId: row.id, deviceId: row.device_id, status: row.status })
  );

  const finished = await query(
    "UPDATE commands SET status = 'success', finished_at = NOW() WHERE status = 'sent' AND sent_at < NOW() - interval '3 seconds' RETURNING id, device_id, status, type_id"
  );
  finished.rows.forEach((row) =>
    broadcastEvent({ type: 'command_status', commandId: row.id, deviceId: row.device_id, status: row.status })
  );
};

const pushMeasurements = async () => {
  const { rows: devices } = await query('SELECT id FROM devices LIMIT 10');
  const { rows: mTypes } = await query('SELECT id, code FROM measurement_types');
  for (const device of devices) {
    for (const mt of mTypes) {
      const value = generateMeasurementValue(mt.code);
      const insert = await query(
        'INSERT INTO measurements (device_id, type_id, captured_at, value_num) VALUES ($1,$2,NOW(),$3) RETURNING id, captured_at',
        [device.id, mt.id, value]
      );
      const measurementId = insert.rows[0].id;
      broadcastEvent({
        type: 'measurement',
        deviceId: device.id,
        measurementId,
        measurementType: mt.code,
        value
      });
    }
  }
};

export const startSimulation = () => {
  setInterval(async () => {
    try {
      await updateCommandStatuses();
      await pushMeasurements();
    } catch (err) {
      // eslint-disable-next-line no-console
      console.error('Simulation tick failed', err);
    }
  }, config.simulationIntervalMs);
};
