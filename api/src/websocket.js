import { WebSocketServer } from 'ws';
import jwt from 'jsonwebtoken';
import { config } from './config.js';
import { query } from './db.js';

const clients = new Set();

const sendSafe = (ws, payload) => {
  try {
    ws.send(JSON.stringify(payload));
  } catch (err) {
    // eslint-disable-next-line no-console
    console.error('WS send failed', err);
  }
};

export const initWebsocket = (server) => {
  const wss = new WebSocketServer({ server, path: '/ws' });

  wss.on('connection', (ws, req) => {
    const url = new URL(req.url, 'http://localhost');
    const token = url.searchParams.get('token');
    if (!token) {
      ws.close(1008, 'Unauthorized');
      return;
    }
    try {
      const payload = jwt.verify(token, config.jwtSecret);
      ws.user = payload;
    } catch (err) {
      ws.close(1008, 'Unauthorized');
      return;
    }

    ws.subscriptions = new Set();
    const clientIp = req.socket.remoteAddress;
    const userAgent = req.headers['user-agent'];
    query(
      'INSERT INTO ws_sessions (user_id, client_ip, user_agent, started_at) VALUES ($1,$2,$3,NOW()) RETURNING id',
      [ws.user.id, clientIp, userAgent || null]
    )
      .then(({ rows }) => {
        ws.sessionId = rows[0].id;
      })
      .catch((err) => {
        // eslint-disable-next-line no-console
        console.error('Failed to log ws session', err);
      });

    clients.add(ws);

    ws.on('message', (raw) => {
      try {
        const msg = JSON.parse(raw.toString());
        if (msg.type === 'subscribe' && msg.deviceId) {
          ws.subscriptions.add(Number(msg.deviceId));
          sendSafe(ws, { type: 'subscribed', deviceId: Number(msg.deviceId) });
        }
        if (msg.type === 'unsubscribe' && msg.deviceId) {
          ws.subscriptions.delete(Number(msg.deviceId));
          sendSafe(ws, { type: 'unsubscribed', deviceId: Number(msg.deviceId) });
        }
      } catch (err) {
        sendSafe(ws, { type: 'error', message: 'Invalid message format' });
      }
    });

    ws.on('close', () => {
      clients.delete(ws);
      if (ws.sessionId) {
        query('UPDATE ws_sessions SET ended_at = NOW() WHERE id = $1', [ws.sessionId]).catch((err) => {
          // eslint-disable-next-line no-console
          console.error('Failed to close ws session', err);
        });
      }
    });

    sendSafe(ws, { type: 'welcome', user: ws.user });
  });

  return wss;
};

export const broadcastEvent = (event) => {
  clients.forEach((ws) => {
    if (!ws.subscriptions || ws.subscriptions.size === 0) return;
    if (event.deviceId && ws.subscriptions.has(Number(event.deviceId))) {
      sendSafe(ws, event);
    }
  });
};
