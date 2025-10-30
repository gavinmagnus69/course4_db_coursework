-- Схема
CREATE SCHEMA IF NOT EXISTS asyncdc_3nf;
SET search_path TO asyncdc_3nf, public;

-- =========================
-- Справочники (вместо ENUM)
-- =========================

CREATE TABLE IF NOT EXISTS user_roles (
  id   SERIAL PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,  -- 'administrator','operator','developer'
  name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS device_states (
  id   SERIAL PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,  -- 'online','offline','error','unknown'
  name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS command_statuses (
  id   SERIAL PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,  -- 'queued','sent','ack','success','error','canceled','timeout'
  name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS visual_types (
  id   SERIAL PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,  -- 'model2d','model3d','heatmap'
  name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS action_types (
  id   SERIAL PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,  -- 'login','logout','send_command','update_config','view_device','upload_model','system'
  name TEXT NOT NULL
);

-- Универсальный справочник типов данных параметров
CREATE TABLE IF NOT EXISTS data_types (
  id   SERIAL PRIMARY KEY,
  code TEXT UNIQUE NOT NULL,      -- 'int','double','text','bool','timestamp'
  name TEXT NOT NULL
);

-- =========================
-- Пользователи
-- =========================

CREATE TABLE IF NOT EXISTS users (
  id            SERIAL PRIMARY KEY,
  login         TEXT UNIQUE NOT NULL,
  full_name     TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  role_id       INTEGER NOT NULL REFERENCES user_roles(id) ON UPDATE CASCADE,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =========================
-- Устройства и классификаторы
-- =========================

CREATE TABLE IF NOT EXISTS device_types (
  id          SERIAL PRIMARY KEY,
  code        TEXT UNIQUE NOT NULL,
  name        TEXT NOT NULL,
  description TEXT
);

CREATE TABLE IF NOT EXISTS devices (
  id               SERIAL PRIMARY KEY,
  name             TEXT NOT NULL,
  type_id          INTEGER NOT NULL REFERENCES device_types(id) ON UPDATE CASCADE,
  serial_number    TEXT UNIQUE,
  firmware_version TEXT,
  state_id         INTEGER NOT NULL REFERENCES device_states(id) ON UPDATE CASCADE,
  last_seen_at     TIMESTAMPTZ,
  added_by_user_id INTEGER REFERENCES users(id) ON UPDATE CASCADE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_devices_type    ON devices(type_id);
CREATE INDEX IF NOT EXISTS idx_devices_state   ON devices(state_id);
CREATE INDEX IF NOT EXISTS idx_devices_lastseen ON devices(last_seen_at DESC);

-- Теги М:N
CREATE TABLE IF NOT EXISTS tags (
  id   SERIAL PRIMARY KEY,
  name TEXT UNIQUE NOT NULL
);

CREATE TABLE IF NOT EXISTS device_tags (
  device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  tag_id    INTEGER NOT NULL REFERENCES tags(id)    ON DELETE CASCADE,
  PRIMARY KEY (device_id, tag_id)
);

-- =========================
-- Конфигурации устройств (история) — 3НФ
-- =========================

-- Версии конфигураций устройства
CREATE TABLE IF NOT EXISTS device_config_versions (
  id         SERIAL PRIMARY KEY,
  device_id  INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  version    INTEGER NOT NULL,                       -- номер версии на устройство
  is_active  BOOLEAN NOT NULL DEFAULT FALSE,
  created_by INTEGER REFERENCES users(id) ON UPDATE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (device_id, version)
);
-- Ровно одна активная конфигурация на устройство
CREATE UNIQUE INDEX IF NOT EXISTS uq_devconf_active
  ON device_config_versions(device_id) WHERE is_active = TRUE;

-- Справочник допустимых параметров конфигов
CREATE TABLE IF NOT EXISTS device_config_params (
  id          SERIAL PRIMARY KEY,
  device_type_id INTEGER NOT NULL REFERENCES device_types(id) ON DELETE CASCADE,
  name        TEXT NOT NULL,        -- 'scan_resolution','max_range', ...
  data_type_id INTEGER NOT NULL REFERENCES data_types(id) ON UPDATE CASCADE,
  unit        TEXT,                 -- 'mm','deg','ms'...
  description TEXT,
  UNIQUE (device_type_id, name)
);

-- Значения параметров для каждой версии конфигурации
CREATE TABLE IF NOT EXISTS device_config_values (
  config_version_id INTEGER NOT NULL REFERENCES device_config_versions(id) ON DELETE CASCADE,
  param_id          INTEGER NOT NULL REFERENCES device_config_params(id)   ON DELETE CASCADE,
  -- EAV-значение в строго одной колонке согласно типу; в БД не проверяется автоматически,
  -- контроль типа делается на уровне приложения/триггеров.
  value_int         BIGINT,
  value_double      DOUBLE PRECISION,
  value_text        TEXT,
  value_bool        BOOLEAN,
  value_ts          TIMESTAMPTZ,
  PRIMARY KEY (config_version_id, param_id)
);

-- =========================
-- Сеансы (WebSocket/клиентские)
-- =========================

CREATE TABLE IF NOT EXISTS ws_sessions (
  id         SERIAL PRIMARY KEY,
  user_id    INTEGER REFERENCES users(id)   ON DELETE SET NULL,
  device_id  INTEGER REFERENCES devices(id) ON DELETE SET NULL,
  client_ip  INET,
  user_agent TEXT,
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  ended_at   TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_ws_sessions_user ON ws_sessions(user_id, started_at DESC);
-- Если запрещены параллельные активные сессии на устройство:
-- CREATE UNIQUE INDEX IF NOT EXISTS uq_ws_device_active ON ws_sessions(device_id) WHERE ended_at IS NULL;

-- =========================
-- Команды — 3НФ
-- =========================

CREATE TABLE IF NOT EXISTS command_types (
  id            SERIAL PRIMARY KEY,
  code          TEXT UNIQUE NOT NULL,
  name          TEXT NOT NULL,
  description   TEXT
);

-- Справочник параметров для каждого типа команды
CREATE TABLE IF NOT EXISTS command_type_params (
  id            SERIAL PRIMARY KEY,
  type_id       INTEGER NOT NULL REFERENCES command_types(id) ON DELETE CASCADE,
  name          TEXT NOT NULL,
  data_type_id  INTEGER NOT NULL REFERENCES data_types(id),
  unit          TEXT,
  description   TEXT,
  UNIQUE (type_id, name)
);

CREATE TABLE IF NOT EXISTS commands (
  id           SERIAL PRIMARY KEY,
  device_id    INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  user_id      INTEGER REFERENCES users(id) ON DELETE SET NULL,
  type_id      INTEGER NOT NULL REFERENCES command_types(id) ON UPDATE CASCADE,
  status_id    INTEGER NOT NULL REFERENCES command_statuses(id) ON UPDATE CASCADE,
  queued_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  sent_at      TIMESTAMPTZ,
  finished_at  TIMESTAMPTZ,
  error_text   TEXT
);
CREATE INDEX IF NOT EXISTS idx_commands_device_time   ON commands(device_id, queued_at DESC);
CREATE INDEX IF NOT EXISTS idx_commands_status        ON commands(status_id);

-- Значения параметров команды (EAV с типизацией через справочник)
CREATE TABLE IF NOT EXISTS command_params (
  command_id     INTEGER NOT NULL REFERENCES commands(id) ON DELETE CASCADE,
  param_id       INTEGER NOT NULL REFERENCES command_type_params(id) ON DELETE CASCADE,
  value_int      BIGINT,
  value_double   DOUBLE PRECISION,
  value_text     TEXT,
  value_bool     BOOLEAN,
  value_ts       TIMESTAMPTZ,
  PRIMARY KEY (command_id, param_id)
);

-- =========================
-- Измерения — 3НФ
-- =========================

CREATE TABLE IF NOT EXISTS measurement_types (
  id      SERIAL PRIMARY KEY,
  code    TEXT UNIQUE NOT NULL,
  name    TEXT NOT NULL,
  unit    TEXT
);

-- Справочник параметров измерения (для сложных пакетов)
CREATE TABLE IF NOT EXISTS measurement_type_params (
  id           SERIAL PRIMARY KEY,
  type_id      INTEGER NOT NULL REFERENCES measurement_types(id) ON DELETE CASCADE,
  name         TEXT NOT NULL,      -- например 'value', 'x','y','z','intensity' и т.д.
  data_type_id INTEGER NOT NULL REFERENCES data_types(id),
  unit         TEXT,
  description  TEXT,
  UNIQUE (type_id, name)
);

-- Факт измерения (метаданные)
CREATE TABLE IF NOT EXISTS measurements (
  id             SERIAL PRIMARY KEY,
  device_id      INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  type_id        INTEGER NOT NULL REFERENCES measurement_types(id) ON UPDATE CASCADE,
  captured_at    TIMESTAMPTZ NOT NULL,
  source_command INTEGER REFERENCES commands(id) ON DELETE SET NULL
);
CREATE INDEX IF NOT EXISTS idx_meas_device_time ON measurements(device_id, captured_at DESC);
CREATE INDEX IF NOT EXISTS idx_meas_type_time   ON measurements(type_id, captured_at DESC);

-- Значения параметров конкретного измерения
CREATE TABLE IF NOT EXISTS measurement_values (
  measurement_id INTEGER NOT NULL REFERENCES measurements(id) ON DELETE CASCADE,
  param_id       INTEGER NOT NULL REFERENCES measurement_type_params(id) ON DELETE CASCADE,
  value_int      BIGINT,
  value_double   DOUBLE PRECISION,
  value_text     TEXT,
  value_bool     BOOLEAN,
  value_ts       TIMESTAMPTZ,
  PRIMARY KEY (measurement_id, param_id)
);

-- =========================
-- Визуализации — 3НФ (без NULL-ветвления)
-- =========================

CREATE TABLE IF NOT EXISTS visuals (
  id          SERIAL PRIMARY KEY,
  device_id   INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  vtype_id    INTEGER NOT NULL REFERENCES visual_types(id) ON UPDATE CASCADE,
  format      TEXT NOT NULL,     -- 'gltf','stl','obj','png'...
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_by  INTEGER REFERENCES users(id) ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_visuals_device ON visuals(device_id, created_at DESC);

-- артефакт «файл по ссылке»
CREATE TABLE IF NOT EXISTS visual_files (
  visual_id INTEGER PRIMARY KEY REFERENCES visuals(id) ON DELETE CASCADE,
  uri       TEXT NOT NULL
);

-- артефакт «бинарный объект»
CREATE TABLE IF NOT EXISTS visual_blobs (
  visual_id INTEGER PRIMARY KEY REFERENCES visuals(id) ON DELETE CASCADE,
  blob      BYTEA NOT NULL
);

-- =========================
-- Аудит — 3НФ (без полиморфизма)
-- =========================

-- Аудит действий пользователей (логины, изменение настроек и т.п.)
CREATE TABLE IF NOT EXISTS user_actions (
  id          SERIAL PRIMARY KEY,
  user_id     INTEGER REFERENCES users(id) ON DELETE SET NULL,
  type_id     INTEGER NOT NULL REFERENCES action_types(id) ON UPDATE CASCADE,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  message     TEXT
);
CREATE INDEX IF NOT EXISTS idx_user_actions_user_time ON user_actions(user_id, occurred_at DESC);

-- Аудит событий устройств
CREATE TABLE IF NOT EXISTS device_events (
  id          SERIAL PRIMARY KEY,
  device_id   INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
  type_id     INTEGER NOT NULL REFERENCES action_types(id) ON UPDATE CASCADE,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  message     TEXT
);
CREATE INDEX IF NOT EXISTS idx_device_events_dev_time ON device_events(device_id, occurred_at DESC);

-- Аудит событий команд
CREATE TABLE IF NOT EXISTS command_events (
  id          SERIAL PRIMARY KEY,
  command_id  INTEGER NOT NULL REFERENCES commands(id) ON DELETE CASCADE,
  type_id     INTEGER NOT NULL REFERENCES action_types(id) ON UPDATE CASCADE,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  message     TEXT
);
CREATE INDEX IF NOT EXISTS idx_command_events_cmd_time ON command_events(command_id, occurred_at DESC);
