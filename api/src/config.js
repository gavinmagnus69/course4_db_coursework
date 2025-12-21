export const config = {
  port: process.env.PORT ? Number(process.env.PORT) : 3000,
  db: {
    host: process.env.DB_HOST || 'localhost',
    port: process.env.DB_PORT ? Number(process.env.DB_PORT) : 5432,
    user: process.env.DB_USER || 'admin',
    password: process.env.DB_PASSWORD || 'admin123',
    database: process.env.DB_NAME || 'mydatabase'
  },
  jwtSecret: process.env.JWT_SECRET || 'dev_secret_change_me',
  simulationIntervalMs: process.env.SIM_INTERVAL_MS ? Number(process.env.SIM_INTERVAL_MS) : 5000
};
