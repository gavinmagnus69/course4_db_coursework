
-- ПОЛЬЗОВАТЕЛИ
CREATE TABLE IF NOT EXISTS users (
  id              SERIAL PRIMARY KEY,
  login           TEXT UNIQUE NOT NULL,
  full_name       TEXT NOT NULL,
  password_hash   TEXT NOT NULL,
  role            user_role NOT NULL DEFAULT 'operator',
  is_active       BOOLEAN NOT NULL DEFAULT true,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ТИПЫ УСТРОЙСТВ
CREATE TABLE IF NOT EXISTS device_types (
  id          BIGSERIAL PRIMARY KEY,
  code        TEXT UNIQUE NOT NULL,
  name        TEXT NOT NULL,
  description TEXT
);

-- УСТРОЙСТВА
CREATE TABLE IF NOT EXISTS devices (
  id                SERIAL PRIMARY KEY,
  name              TEXT NOT NULL,
  type_id           BIGINT NOT NULL REFERENCES device_types(id) ON UPDATE CASCADE,
  serial_number     TEXT UNIQUE,
  firmware_version  TEXT,
  state             device_state NOT NULL DEFAULT 'unknown',
  last_seen_at      TIMESTAMPTZ,
  added_by_user_id  INTEGER REFERENCES users(id) ON UPDATE CASCADE,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);


-- ТЕГИ
CREATE TABLE IF NOT EXISTS tags (
  id    BIGSERIAL PRIMARY KEY,
  name  TEXT UNIQUE NOT NULL
);

CREATE TABLE IF NOT EXISTS device_tags (
  device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  tag_id    BIGINT  NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
  PRIMARY KEY (device_id, tag_id)
);

-- КОНФИГИ УСТРОЙСТВ (ИСТОРИЯ)
CREATE TABLE IF NOT EXISTS device_configs (
  id               BIGSERIAL PRIMARY KEY,
  device_id        INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  version          INT  NOT NULL,
  is_active        BOOLEAN NOT NULL DEFAULT false,
  config           JSONB NOT NULL,
  created_by       INTEGER REFERENCES users(id) ON UPDATE CASCADE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (device_id, version)
);


-- СЕАНСЫ (WebSocket/клиентские)
CREATE TABLE IF NOT EXISTS ws_sessions (
  id           SERIAL PRIMARY KEY,
  user_id      INTEGER REFERENCES users(id) ON DELETE SET NULL,
  device_id    INTEGER REFERENCES devices(id) ON DELETE SET NULL,
  client_ip    INET,
  user_agent   TEXT,
  started_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  ended_at     TIMESTAMPTZ
);

-- ТИПЫ КОМАНД
CREATE TABLE IF NOT EXISTS command_types (
  id            BIGSERIAL PRIMARY KEY,
  code          TEXT UNIQUE NOT NULL,
  name          TEXT NOT NULL,
  params_schema JSONB,
  description   TEXT
);


-- КОМАНДЫ
CREATE TABLE IF NOT EXISTS commands (
  id            SERIAL PRIMARY KEY,
  device_id     INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  user_id       INTEGER REFERENCES users(id) ON DELETE SET NULL,
  type_id       BIGINT  NOT NULL REFERENCES command_types(id) ON UPDATE CASCADE,
  params        JSONB,
  status        command_status NOT NULL DEFAULT 'queued',
  queued_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  sent_at       TIMESTAMPTZ,
  finished_at   TIMESTAMPTZ,
  error_text    TEXT
);


-- ТИПЫ ИЗМЕРЕНИЙ
CREATE TABLE IF NOT EXISTS measurement_types (
  id      BIGSERIAL PRIMARY KEY,
  code    TEXT UNIQUE NOT NULL,
  name    TEXT NOT NULL,
  unit    TEXT
);

-- ИЗМЕРЕНИЯ / ТЕЛЕМЕТРИЯ
CREATE TABLE IF NOT EXISTS measurements (
  id              BIGSERIAL PRIMARY KEY,
  device_id       INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  type_id         BIGINT  NOT NULL REFERENCES measurement_types(id) ON UPDATE CASCADE,
  captured_at     TIMESTAMPTZ NOT NULL,
  value_num       DOUBLE PRECISION,
  data            JSONB,
  source_command  INTEGER REFERENCES commands(id) ON DELETE SET NULL
);


-- ВИЗУАЛИЗАЦИИ / МОДЕЛИ
CREATE TABLE IF NOT EXISTS visuals (
  id           BIGSERIAL PRIMARY KEY,
  device_id    INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  vtype        visual_type NOT NULL,
  uri          TEXT,
  blob         BYTEA,
  format       TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by   INTEGER REFERENCES users(id) ON UPDATE CASCADE
);

-- АУДИТ / ЖУРНАЛЫ
CREATE TABLE IF NOT EXISTS audit_log (
  id            BIGSERIAL PRIMARY KEY,
  user_id       INTEGER REFERENCES users(id) ON DELETE SET NULL,
  action        action_type NOT NULL,
  object_type   TEXT,
  object_id     TEXT,
  ts            TIMESTAMPTZ NOT NULL DEFAULT now(),
  details       JSONB
);