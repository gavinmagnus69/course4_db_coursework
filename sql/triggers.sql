
SET search_path TO asyncdc;

-- Maintain last_seen_at and set device state to online when telemetry arrives
CREATE OR REPLACE FUNCTION set_device_last_seen()
RETURNS trigger AS $$
BEGIN
  UPDATE devices
  SET last_seen_at = NEW.captured_at,
      state = 'online'
  WHERE id = NEW.device_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_measurements_set_device_last_seen ON measurements;
CREATE TRIGGER trg_measurements_set_device_last_seen
AFTER INSERT ON measurements
FOR EACH ROW
EXECUTE FUNCTION set_device_last_seen();

-- Ensure device_configs versioning and single active version per device
CREATE OR REPLACE FUNCTION device_config_versioning()
RETURNS trigger AS $$
DECLARE
  next_version INT;
BEGIN
  IF NEW.version IS NULL THEN
    SELECT COALESCE(MAX(version), 0) + 1 INTO next_version FROM device_configs WHERE device_id = NEW.device_id;
    NEW.version := next_version;
  END IF;

  IF NEW.is_active THEN
    UPDATE device_configs
    SET is_active = false
    WHERE device_id = NEW.device_id AND id <> COALESCE(NEW.id, 0);
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_device_configs_versioning ON device_configs;
CREATE TRIGGER trg_device_configs_versioning
BEFORE INSERT OR UPDATE ON device_configs
FOR EACH ROW
EXECUTE FUNCTION device_config_versioning();

-- Helper: create command by type code (creates type if missing)
CREATE OR REPLACE FUNCTION create_command_by_code(
  p_device_id INT,
  p_user_id INT,
  p_type_code TEXT,
  p_params JSONB DEFAULT '{}'::jsonb
) RETURNS INTEGER AS $$
DECLARE
  v_type_id BIGINT;
  v_cmd_id INT;
BEGIN
  INSERT INTO command_types (code, name)
    VALUES (p_type_code, p_type_code)
    ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name
    RETURNING id INTO v_type_id;

  INSERT INTO commands (device_id, user_id, type_id, params, status)
    VALUES (p_device_id, p_user_id, v_type_id, p_params, 'queued')
    RETURNING id INTO v_cmd_id;

  RETURN v_cmd_id;
END;
$$ LANGUAGE plpgsql;

-- Helper: add measurement by type code (creates type if missing)
CREATE OR REPLACE FUNCTION add_measurement(
  p_device_id INT,
  p_type_code TEXT,
  p_value DOUBLE PRECISION,
  p_captured_at TIMESTAMPTZ DEFAULT NOW(),
  p_source_command INT DEFAULT NULL
) RETURNS BIGINT AS $$
DECLARE
  v_type_id BIGINT;
  v_meas_id BIGINT;
BEGIN
  INSERT INTO measurement_types (code, name)
    VALUES (p_type_code, p_type_code)
    ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name
    RETURNING id INTO v_type_id;

  INSERT INTO measurements (device_id, type_id, captured_at, value_num, source_command)
    VALUES (p_device_id, v_type_id, p_captured_at, p_value, p_source_command)
    RETURNING id INTO v_meas_id;

  RETURN v_meas_id;
END;
$$ LANGUAGE plpgsql;

-- Helper: add device tag
CREATE OR REPLACE FUNCTION add_device_tag(p_device_id INT, p_tag TEXT) RETURNS VOID AS $$
DECLARE
  v_tag_id BIGINT;
BEGIN
  INSERT INTO tags (name)
    VALUES (p_tag)
    ON CONFLICT (name) DO UPDATE SET name = EXCLUDED.name
    RETURNING id INTO v_tag_id;

  INSERT INTO device_tags (device_id, tag_id)
    VALUES (p_device_id, v_tag_id)
    ON CONFLICT DO NOTHING;
END;
$$ LANGUAGE plpgsql;

-- Helper: create config version and optionally activate
CREATE OR REPLACE FUNCTION create_device_config(
  p_device_id INT,
  p_config JSONB,
  p_created_by INT,
  p_activate BOOLEAN DEFAULT FALSE
) RETURNS BIGINT AS $$
DECLARE
  v_cfg_id BIGINT;
BEGIN
  INSERT INTO device_configs (device_id, version, is_active, config, created_by)
    VALUES (p_device_id, NULL, p_activate, p_config, p_created_by)
    RETURNING id INTO v_cfg_id;

  IF p_activate THEN
    UPDATE device_configs
    SET is_active = false
    WHERE device_id = p_device_id AND id <> v_cfg_id;
  END IF;

  RETURN v_cfg_id;
END;
$$ LANGUAGE plpgsql;
