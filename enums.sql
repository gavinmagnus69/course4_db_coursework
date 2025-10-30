-- Типы (ENUM)
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role') THEN
    CREATE TYPE user_role AS ENUM ('administrator','operator','developer');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'device_state') THEN
    CREATE TYPE device_state AS ENUM ('online','offline','error','unknown');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'command_status') THEN
    CREATE TYPE command_status AS ENUM ('queued','sent','ack','success','error','canceled','timeout');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'visual_type') THEN
    CREATE TYPE visual_type AS ENUM ('model2d','model3d','heatmap');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'action_type') THEN
    CREATE TYPE action_type AS ENUM ('login','logout','send_command','update_config','view_device','upload_model','system');
  END IF;
END$$;