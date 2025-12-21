import express from 'express';
import cors from 'cors';
import http from 'http';
import { config } from './config.js';
import { authRouter } from './routes/auth.js';
import { usersRouter } from './routes/users.js';
import { devicesRouter } from './routes/devices.js';
import { commandsRouter } from './routes/commands.js';
import { measurementsRouter } from './routes/measurements.js';
import { typesRouter } from './routes/types.js';
import { tagsRouter } from './routes/tags.js';
import { configsRouter } from './routes/configs.js';
import { visualsRouter } from './routes/visuals.js';
import { auditRouter } from './routes/audit.js';
import { initWebsocket } from './websocket.js';
import { runSeeds } from './seed.js';
import { startSimulation } from './simulation.js';

const app = express();
app.use(cors());
app.use(express.json());

app.get('/health', (_req, res) => res.json({ status: 'ok' }));

app.use('/api/auth', authRouter);
app.use('/api/users', usersRouter);
app.use('/api/devices', devicesRouter);
app.use('/api/devices/:deviceId/commands', commandsRouter);
app.use('/api/devices/:deviceId/measurements', measurementsRouter);
app.use('/api/devices/:deviceId/tags', tagsRouter);
app.use('/api/devices/:deviceId/configs', configsRouter);
app.use('/api/devices/:deviceId/visuals', visualsRouter);
app.use('/api/types', typesRouter);
app.use('/api/audit', auditRouter);

const server = http.createServer(app);
initWebsocket(server);

const start = async () => {
  await runSeeds();
  startSimulation();
  server.listen(config.port, () => {
    // eslint-disable-next-line no-console
    console.log(`API listening on ${config.port}`);
  });
};

start().catch((err) => {
  // eslint-disable-next-line no-console
  console.error('Failed to start server', err);
  process.exit(1);
});
