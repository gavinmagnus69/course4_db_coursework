SET search_path TO asyncdc;
INSERT INTO users (login, full_name, password_hash, role)
VALUES ('admin', 'System Administrator', 'changeme_hashed', 'administrator')
ON CONFLICT (login) DO NOTHING;

INSERT INTO device_types (code, name, description) VALUES
('laser_sensor', 'Лазерный сканнер', 'Устройства лазерного сканнирования'),
('motor_ctrl', 'Контроллер двигателя', 'Устройство для управления приводами'),
('camera_ip', 'IP Камера', 'Устройство видеонаблюдения')
ON CONFLICT (code) DO NOTHING;


INSERT INTO devices (name, type_id, serial_number, firmware_version, state, last_seen_at, added_by_user_id)
SELECT 'LaserScan-01', dt.id, 'LS-001', 'v1.0.2', 'online', now(), 1
FROM device_types dt WHERE dt.code = 'laser_sensor'
ON CONFLICT (serial_number) DO NOTHING;

INSERT INTO devices (name, type_id, serial_number, firmware_version, state, last_seen_at, added_by_user_id)
SELECT 'MotorUnit-10', dt.id, 'MC-010', 'v2.3.1', 'offline', NULL, 1
FROM device_types dt WHERE dt.code = 'motor_ctrl'
ON CONFLICT (serial_number) DO NOTHING;

INSERT INTO devices (name, type_id, serial_number, firmware_version, state, last_seen_at, added_by_user_id)
SELECT 'CamFront-A', dt.id, 'IP-1001', 'v3.4.9', 'online', now(), 1
FROM device_types dt WHERE dt.code = 'camera_ip'
ON CONFLICT (serial_number) DO NOTHING;


-- ====== TAGS ======
INSERT INTO tags (name) VALUES
('test'),
('production'),
('lab')
ON CONFLICT (name) DO NOTHING;


-- ====== DEVICE TAGS ======
INSERT INTO device_tags (device_id, tag_id)
SELECT d.id, t.id FROM devices d, tags t WHERE d.serial_number='LS-001' AND t.name='lab'
ON CONFLICT DO NOTHING;

INSERT INTO device_tags (device_id, tag_id)
SELECT d.id, t.id FROM devices d, tags t WHERE d.serial_number='MC-010' AND t.name='production'
ON CONFLICT DO NOTHING;

-- ====== DEVICE CONFIG HISTORY ======
INSERT INTO device_configs (device_id, version, is_active, config, created_by)
SELECT d.id, 1, true, '{"scan_resolution":0.5,"max_range":5000}', 1
FROM devices d WHERE d.serial_number='LS-001'
ON CONFLICT DO NOTHING;

-- ====== COMMAND TYPES ======
INSERT INTO command_types (code, name, params_schema, description) VALUES
('scan_surface', 'Сканировать поверхность', '{"type":"object","properties":{"resolution":{"type":"number"}}}', 'Запуск лазерного сканирования'),
('set_speed', 'Установить скорость двигателя', '{"type":"object","properties":{"speed":{"type":"number"}}}', 'Управление приводом'),
('camera_snapshot', 'Сделать снимок', NULL, 'Получение изображения с камеры')
ON CONFLICT (code) DO NOTHING;


-- ====== COMMANDS ======
INSERT INTO commands (device_id, user_id, type_id, params, status)
SELECT d.id, 1, ct.id, '{"resolution":0.25}', 'queued'
FROM devices d, command_types ct
WHERE d.serial_number='LS-001' AND ct.code='scan_surface';

INSERT INTO commands (device_id, user_id, type_id, params, status)
SELECT d.id, 1, ct.id, '{"speed":150}', 'queued'
FROM devices d, command_types ct
WHERE d.serial_number='MC-010' AND ct.code='set_speed';


-- ====== MEASUREMENT TYPES ======
INSERT INTO measurement_types (code, name, unit) VALUES
('distance', 'Расстояние', 'mm'),
('rpm', 'Обороты двигателя', 'rpm')
ON CONFLICT (code) DO NOTHING;

-- ====== MEASUREMENTS ======
INSERT INTO measurements (device_id, type_id, captured_at, value_num, data)
SELECT d.id, mt.id, now(), NULL, '{"points":[[0,0,12.4],[1,0,12.5],[2,0,12.45]]}'
FROM devices d, measurement_types mt
WHERE d.serial_number='LS-001' AND mt.code='distance';

INSERT INTO measurements (device_id, type_id, captured_at, value_num)
SELECT d.id, mt.id, now(), 1450
FROM devices d, measurement_types mt
WHERE d.serial_number='MC-010' AND mt.code='rpm';

-- ====== VISUALS (пример 3D модели) ======
INSERT INTO visuals (device_id, vtype, uri, format, created_by)
SELECT d.id, 'model3d', '/models/scan_ls001.gltf', 'gltf', 1
FROM devices d WHERE d.serial_number='LS-001'
ON CONFLICT DO NOTHING;


-- ====== AUDIT LOG ======
INSERT INTO audit_log (user_id, action, object_type, object_id, details)
VALUES (1, 'system', 'init', 'initial_seed', '{"message":"Initial database seed applied"}');