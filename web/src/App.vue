<template>
  <div class="page">
    <header class="header card">
      <div>
        <h1>AsyncDC Console</h1>
        <p class="muted">Devices, commands, and telemetry (simulated)</p>
      </div>
      <div v-if="user" class="user">
        <div>
          <div>{{ user.full_name }} ({{ user.role }})</div>
          <div class="muted">{{ user.login }}</div>
        </div>
        <button @click="logout">Logout</button>
      </div>
    </header>

    <div v-if="!user" class="card auth-card">
      <h2>Login</h2>
      <form @submit.prevent="doLogin" class="grid" style="grid-template-columns: 1fr;">
        <label>
          <div class="muted">Login</div>
          <input v-model="loginForm.login" autocomplete="username" />
        </label>
        <label>
          <div class="muted">Password</div>
          <input v-model="loginForm.password" type="password" autocomplete="current-password" />
        </label>
        <button type="submit">Sign in</button>
        <div v-if="loginError" class="error">{{ loginError }}</div>
        <div class="muted">Default admin: login <code>admin</code> / password <code>admin1234</code></div>
      </form>
    </div>

    <div v-else class="grid main">
      <div class="card">
        <div class="section-head">
          <h3>Devices</h3>
          <div class="grid" style="grid-template-columns: 1fr auto; gap: 8px; align-items: center; min-width: 280px;">
            <input v-model="deviceSearch" @keyup.enter="loadDevices" placeholder="Search by name or type" />
            <button @click="loadDevices">Search</button>
          </div>
        </div>
        <div v-if="devices.length === 0" class="muted">No devices yet.</div>
        <ul class="list">
          <li
            v-for="d in devices"
            :key="d.id"
            :class="{ active: selectedDevice && selectedDevice.id === d.id }"
            @click="selectDevice(d)"
          >
            <div class="title">{{ d.name }}</div>
            <div class="muted">State: {{ d.state }} • Type: {{ d.type_name }}</div>
          </li>
        </ul>
      </div>

      <div class="card" v-if="selectedDevice">
        <div class="section-head">
          <h3>{{ selectedDevice.name }}</h3>
          <span class="pill">{{ selectedDevice.state }}</span>
        </div>

        <div class="grid" style="grid-template-columns: 1fr 1fr;">
          <div>
            <h4>Commands</h4>
            <form @submit.prevent="sendCommand" class="grid" style="grid-template-columns: 1fr auto;">
              <input v-model="commandForm.type_code" placeholder="command code (e.g. ping)" />
              <button type="submit">Send</button>
            </form>
            <ul class="list small">
              <li v-for="c in commands" :key="c.id">
                <div class="title">#{{ c.id }} - {{ c.type_code }}</div>
                <div class="muted">Status: {{ c.status }} • queued at {{ new Date(c.queued_at).toLocaleTimeString() }}</div>
              </li>
            </ul>
            <button
              v-if="commandsPage.hasMore"
              @click="loadCommands(selectedDevice.id)"
              :disabled="commandsPage.loading"
            >
              {{ commandsPage.loading ? 'Loading...' : 'Load more' }}
            </button>
          </div>

          <div>
            <h4>Measurements</h4>
            <div class="muted">Live updates via WebSocket</div>
            <ul class="list small">
              <li v-for="m in measurements" :key="m.id">
                <div class="title">{{ m.type_code }}: {{ m.value_num?.toFixed(1) ?? m.value_num }} {{ m.unit || '' }}</div>
                <div class="muted">{{ new Date(m.captured_at).toLocaleTimeString() }}</div>
              </li>
            </ul>
            <button
              v-if="measurementsPage.hasMore"
              @click="loadMeasurements(selectedDevice.id)"
              :disabled="measurementsPage.loading"
            >
              {{ measurementsPage.loading ? 'Loading...' : 'Load more' }}
            </button>
            <div class="section-head" style="margin-top: 12px;">
              <h4>Tags</h4>
            </div>
            <div class="muted">{{ deviceTags.map(t => t.name).join(', ') || 'No tags' }}</div>
            <form class="grid" style="grid-template-columns: 1fr auto; margin-top: 6px;" @submit.prevent="addTag">
              <input v-model="tagForm.name" placeholder="tag name" />
              <button type="submit">Add tag</button>
            </form>
            <div v-if="tagMsg" class="success">{{ tagMsg }}</div>
            <div v-if="tagErr" class="error">{{ tagErr }}</div>
          </div>
        </div>
        <div class="grid" style="grid-template-columns: 1fr 1fr; margin-top: 12px;">
          <div class="card-lite">
            <div class="section-head">
              <h4>Configs</h4>
              <span class="muted">latest 20</span>
            </div>
            <form class="grid" style="grid-template-columns: 1fr;" @submit.prevent="addConfig">
              <textarea v-model="configForm.json" placeholder='{"key":"value"}' rows="3"></textarea>
              <button type="submit">Save new version</button>
            </form>
            <div v-if="configMsg" class="success">{{ configMsg }}</div>
            <div v-if="configErr" class="error">{{ configErr }}</div>
            <ul class="list small">
              <li v-for="c in deviceConfigs" :key="c.id">
                <div class="title">v{{ c.version }} <span v-if="c.is_active">(active)</span></div>
                <div class="muted">{{ new Date(c.created_at).toLocaleTimeString() }}</div>
              </li>
            </ul>
          </div>
          <div class="card-lite">
            <div class="section-head">
              <h4>Visuals</h4>
              <span class="muted">latest 20</span>
            </div>
            <form class="grid" style="grid-template-columns: 1fr;" @submit.prevent="addVisual">
              <input v-model="visualForm.uri" placeholder="uri (https://...)" />
              <input v-model="visualForm.format" placeholder="format (png, glb, etc)" />
              <select v-model="visualForm.vtype">
                <option value="model2d">model2d</option>
                <option value="model3d">model3d</option>
                <option value="heatmap">heatmap</option>
              </select>
              <button type="submit">Add visual</button>
            </form>
            <div v-if="visualMsg" class="success">{{ visualMsg }}</div>
            <div v-if="visualErr" class="error">{{ visualErr }}</div>
            <ul class="list small">
              <li v-for="v in deviceVisuals" :key="v.id">
                <div class="title">{{ v.vtype }} - {{ v.format || 'n/a' }}</div>
                <div class="muted">{{ v.uri }}</div>
              </li>
            </ul>
          </div>
        </div>
      </div>

      <div class="card" v-if="user && user.role === 'administrator'">
        <div class="section-head">
          <h3>Admin panel</h3>
          <span class="muted">Manage users, devices, types</span>
        </div>
        <div class="grid" style="grid-template-columns: 1fr 1fr;">
          <div>
            <h4>Create user</h4>
            <form class="grid" style="grid-template-columns: 1fr;" @submit.prevent="addUser">
              <input v-model="newUserForm.login" placeholder="login" />
              <input v-model="newUserForm.full_name" placeholder="full name" />
              <input v-model="newUserForm.password" placeholder="password" type="password" />
              <select v-model="newUserForm.role">
                <option value="operator">operator</option>
                <option value="developer">developer</option>
                <option value="administrator">administrator</option>
              </select>
              <button type="submit">Create user</button>
              <div v-if="newUserMsg" class="success">{{ newUserMsg }}</div>
              <div v-if="newUserErr" class="error">{{ newUserErr }}</div>
            </form>
          </div>
          <div>
            <h4>Create device</h4>
            <form class="grid" style="grid-template-columns: 1fr;" @submit.prevent="addDevice">
              <input v-model="newDeviceForm.name" placeholder="device name" />
              <input v-model="newDeviceForm.type_code" placeholder="type code (e.g. sensor)" />
              <input v-model="newDeviceForm.serial_number" placeholder="serial number" />
              <input v-model="newDeviceForm.firmware_version" placeholder="firmware version" />
              <button type="submit">Create device</button>
              <div v-if="newDeviceMsg" class="success">{{ newDeviceMsg }}</div>
              <div v-if="newDeviceErr" class="error">{{ newDeviceErr }}</div>
            </form>
          </div>
        </div>
        <div class="grid" style="grid-template-columns: 1fr 1fr; margin-top: 16px;">
          <div>
            <h4>Create command type</h4>
            <form class="grid" style="grid-template-columns: 1fr;" @submit.prevent="addCommandType">
              <input v-model="newCommandTypeForm.code" placeholder="code (e.g. reboot)" />
              <input v-model="newCommandTypeForm.name" placeholder="name" />
              <input v-model="newCommandTypeForm.description" placeholder="description" />
              <button type="submit">Create command type</button>
              <div v-if="newCommandTypeMsg" class="success">{{ newCommandTypeMsg }}</div>
              <div v-if="newCommandTypeErr" class="error">{{ newCommandTypeErr }}</div>
            </form>
          </div>
          <div>
            <h4>Create measurement type</h4>
            <form class="grid" style="grid-template-columns: 1fr;" @submit.prevent="addMeasurementType">
              <input v-model="newMeasurementTypeForm.code" placeholder="code (e.g. temp)" />
              <input v-model="newMeasurementTypeForm.name" placeholder="name" />
              <input v-model="newMeasurementTypeForm.unit" placeholder="unit (optional)" />
              <button type="submit">Create measurement type</button>
              <div v-if="newMeasurementTypeMsg" class="success">{{ newMeasurementTypeMsg }}</div>
              <div v-if="newMeasurementTypeErr" class="error">{{ newMeasurementTypeErr }}</div>
            </form>
          </div>
        </div>
        <div class="grid" style="grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); margin-top: 16px;">
          <div class="card-lite">
            <h4>Users</h4>
            <ul class="list small">
              <li v-for="u in usersList" :key="u.id">
                <div class="title">{{ u.full_name }} ({{ u.role }})</div>
                <div class="muted">{{ u.login }}</div>
              </li>
            </ul>
          </div>
          <div class="card-lite">
            <h4>Devices</h4>
            <ul class="list small">
              <li v-for="d in devices" :key="d.id">
                <div class="title">{{ d.name }}</div>
                <div class="muted">State: {{ d.state }} • Type: {{ d.type_name }}</div>
              </li>
            </ul>
          </div>
          <div class="card-lite">
            <h4>Command types</h4>
            <ul class="list small">
              <li v-for="ct in commandTypes" :key="ct.id">
                <div class="title">{{ ct.code }}</div>
                <div class="muted">{{ ct.name }}</div>
              </li>
            </ul>
          </div>
          <div class="card-lite">
            <h4>Measurement types</h4>
            <ul class="list small">
              <li v-for="mt in measurementTypes" :key="mt.id">
                <div class="title">{{ mt.code }}</div>
                <div class="muted">{{ mt.name }} <span v-if="mt.unit">({{ mt.unit }})</span></div>
              </li>
            </ul>
          </div>
          <div class="card-lite">
            <div class="section-head">
              <h4>Audit log</h4>
              <button @click="() => loadAudit(true)">Refresh</button>
            </div>
            <ul class="list small">
              <li v-for="a in auditLog" :key="a.id">
                <div class="title">{{ a.action }} — {{ a.object_type }} {{ a.object_id || '' }}</div>
                <div class="muted">{{ new Date(a.ts).toLocaleString() }} by {{ a.user_login || 'system' }}</div>
              </li>
            </ul>
            <button v-if="auditPage.hasMore" @click="loadAudit()" :disabled="auditPage.loading">
              {{ auditPage.loading ? 'Loading...' : 'Load more' }}
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue';
import {
  login as loginApi,
  fetchMe,
  fetchDevices,
  fetchCommands,
  fetchMeasurements,
  createCommand,
  setToken,
  createDevice,
  createUser,
  createCommandType,
  createMeasurementType,
  fetchUsers,
  fetchCommandTypes,
  fetchMeasurementTypes,
  fetchDeviceTags,
  addDeviceTag,
  fetchConfigs,
  createConfig,
  fetchVisuals,
  createVisual,
  fetchAuditLog
} from './api';

const user = ref(null);
const devices = ref([]);
const selectedDevice = ref(null);
const commands = ref([]);
const measurements = ref([]);
const commandsPage = ref({ offset: 0, limit: 5, hasMore: true, loading: false });
const measurementsPage = ref({ offset: 0, limit: 5, hasMore: true, loading: false });
const loginForm = ref({ login: 'admin', password: 'admin1234' });
const loginError = ref('');
const commandForm = ref({ type_code: 'ping' });
const newDeviceForm = ref({ name: '', type_code: 'sensor', serial_number: '', firmware_version: '' });
const newDeviceMsg = ref('');
const newDeviceErr = ref('');
const newUserForm = ref({ login: '', password: '', full_name: '', role: 'operator' });
const newUserMsg = ref('');
const newUserErr = ref('');
const newCommandTypeForm = ref({ code: '', name: '', description: '' });
const newCommandTypeMsg = ref('');
const newCommandTypeErr = ref('');
const newMeasurementTypeForm = ref({ code: '', name: '', unit: '' });
const newMeasurementTypeMsg = ref('');
const newMeasurementTypeErr = ref('');
const usersList = ref([]);
const commandTypes = ref([]);
const measurementTypes = ref([]);
const deviceTags = ref([]);
const tagForm = ref({ name: '' });
const tagMsg = ref('');
const tagErr = ref('');
const deviceConfigs = ref([]);
const configForm = ref({ json: '' });
const configMsg = ref('');
const configErr = ref('');
const deviceVisuals = ref([]);
const visualForm = ref({ uri: '', vtype: 'model2d', format: '' });
const visualMsg = ref('');
const visualErr = ref('');
const deviceSearch = ref('');
const auditLog = ref([]);
const auditPage = ref({ limit: 20, offset: 0, loading: false, hasMore: true });
let ws;

const connectSocket = () => {
  if (!user.value) return;
  if (ws) {
    ws.close();
    ws = null;
  }
  const envWs = import.meta.env.VITE_WS_URL;
  const protocol = window.location.protocol === 'https:' ? 'wss' : 'ws';
  const defaultHost = `${protocol}://localhost:3000`;
  const base = envWs || defaultHost;
  const socket = new WebSocket(`${base}/ws?token=${localStorage.getItem('token')}`);
  socket.onopen = () => {
    if (selectedDevice.value) {
      socket.send(JSON.stringify({ type: 'subscribe', deviceId: selectedDevice.value.id }));
    }
  };
  socket.onmessage = (evt) => {
    const msg = JSON.parse(evt.data);
    if (msg.type === 'command_status' && selectedDevice.value && msg.deviceId === selectedDevice.value.id) {
      const idx = commands.value.findIndex((c) => c.id === msg.commandId);
      if (idx >= 0) {
        commands.value[idx].status = msg.status;
        commands.value = [...commands.value];
      }
    }
    if (msg.type === 'measurement' && selectedDevice.value && msg.deviceId === selectedDevice.value.id) {
      measurements.value = [
        { id: msg.measurementId, type_code: msg.measurementType, value_num: msg.value, captured_at: new Date().toISOString() },
        ...measurements.value
      ];
      if (measurements.value.length > measurementsPage.value.limit) {
        measurements.value = measurements.value.slice(0, measurementsPage.value.limit);
      }
    }
  };
  socket.onclose = () => {
    ws = null;
  };
  ws = socket;
};

const doLogin = async () => {
  try {
    const { data } = await loginApi(loginForm.value.login, loginForm.value.password);
    setToken(data.token);
    user.value = data.user;
    loginError.value = '';
    await loadDevices();
    await loadAdminLists();
    connectSocket();
  } catch (err) {
    loginError.value = err.response?.data?.error || 'Login failed';
  }
};

const logout = () => {
  setToken('');
  user.value = null;
  selectedDevice.value = null;
  commands.value = [];
  measurements.value = [];
  usersList.value = [];
  commandTypes.value = [];
  measurementTypes.value = [];
  if (ws) ws.close();
};

const loadDevices = async () => {
  const params = deviceSearch.value ? { search: deviceSearch.value } : {};
  const { data } = await fetchDevices(params);
  devices.value = data;
  if (!selectedDevice.value && data.length) {
    selectDevice(data[0]);
  } else if (selectedDevice.value) {
    const match = data.find((d) => d.id === selectedDevice.value.id);
    if (!match && data.length) {
      selectDevice(data[0]);
    }
  }
};

const loadAdminLists = async () => {
  if (!user.value || user.value.role !== 'administrator') return;
  const [usersResp, cmdTypesResp, measTypesResp] = await Promise.all([
    fetchUsers(),
    fetchCommandTypes(),
    fetchMeasurementTypes()
  ]);
  usersList.value = usersResp.data;
  commandTypes.value = cmdTypesResp.data;
  measurementTypes.value = measTypesResp.data;
  await loadAudit(true);
};

const selectDevice = async (device) => {
  selectedDevice.value = device;
  if (ws) {
    ws.send(JSON.stringify({ type: 'subscribe', deviceId: device.id }));
  }
  commands.value = [];
  measurements.value = [];
  deviceTags.value = [];
  deviceConfigs.value = [];
  deviceVisuals.value = [];
  commandsPage.value = { offset: 0, limit: commandsPage.value.limit, hasMore: true, loading: false };
  measurementsPage.value = { offset: 0, limit: measurementsPage.value.limit, hasMore: true, loading: false };
  await Promise.all([
    loadCommands(device.id, true),
    loadMeasurements(device.id, true),
    loadTags(device.id),
    loadConfigs(device.id),
    loadVisuals(device.id)
  ]);
};

const loadCommands = async (deviceId, reset = false) => {
  if (commandsPage.value.loading) return;
  commandsPage.value.loading = true;
  const params = { limit: commandsPage.value.limit, offset: reset ? 0 : commandsPage.value.offset };
  const { data } = await fetchCommands(deviceId, params);
  commands.value = reset ? data : [...commands.value, ...data];
  commandsPage.value.hasMore = data.length === commandsPage.value.limit;
  commandsPage.value.offset = reset ? data.length : commandsPage.value.offset + data.length;
  commandsPage.value.loading = false;
};

const loadMeasurements = async (deviceId, reset = false) => {
  if (measurementsPage.value.loading) return;
  measurementsPage.value.loading = true;
  const params = { limit: measurementsPage.value.limit, offset: reset ? 0 : measurementsPage.value.offset };
  const { data } = await fetchMeasurements(deviceId, params);
  measurements.value = reset ? data : [...measurements.value, ...data];
  measurementsPage.value.hasMore = data.length === measurementsPage.value.limit;
  measurementsPage.value.offset = reset ? data.length : measurementsPage.value.offset + data.length;
  measurementsPage.value.loading = false;
};

const sendCommand = async () => {
  if (!selectedDevice.value) return;
  const { data } = await createCommand(selectedDevice.value.id, { type_code: commandForm.value.type_code });
  commands.value = [data, ...commands.value];
};

const addDevice = async () => {
  newDeviceMsg.value = '';
  newDeviceErr.value = '';
  try {
    await createDevice(newDeviceForm.value);
    newDeviceMsg.value = 'Device created';
    newDeviceForm.value = { name: '', type_code: 'sensor', serial_number: '', firmware_version: '' };
    await loadDevices();
    await loadAdminLists();
  } catch (err) {
    newDeviceErr.value = err.response?.data?.error || 'Failed to create device';
  }
};

const addUser = async () => {
  newUserMsg.value = '';
  newUserErr.value = '';
  try {
    await createUser(newUserForm.value);
    newUserMsg.value = 'User created';
    newUserForm.value = { login: '', password: '', full_name: '', role: 'operator' };
    await loadAdminLists();
  } catch (err) {
    newUserErr.value = err.response?.data?.error || 'Failed to create user';
  }
};

const addCommandType = async () => {
  newCommandTypeMsg.value = '';
  newCommandTypeErr.value = '';
  try {
    await createCommandType(newCommandTypeForm.value);
    newCommandTypeMsg.value = 'Command type created';
    newCommandTypeForm.value = { code: '', name: '', description: '' };
    await loadAdminLists();
  } catch (err) {
    newCommandTypeErr.value = err.response?.data?.error || 'Failed to create command type';
  }
};

const addMeasurementType = async () => {
  newMeasurementTypeMsg.value = '';
  newMeasurementTypeErr.value = '';
  try {
    await createMeasurementType(newMeasurementTypeForm.value);
    newMeasurementTypeMsg.value = 'Measurement type created';
    newMeasurementTypeForm.value = { code: '', name: '', unit: '' };
    await loadAdminLists();
  } catch (err) {
    newMeasurementTypeErr.value = err.response?.data?.error || 'Failed to create measurement type';
  }
};

const loadTags = async (deviceId) => {
  const { data } = await fetchDeviceTags(deviceId);
  deviceTags.value = data;
};

const addTag = async () => {
  if (!selectedDevice.value) return;
  tagMsg.value = '';
  tagErr.value = '';
  try {
    await addDeviceTag(selectedDevice.value.id, { name: tagForm.value.name });
    tagMsg.value = 'Tag added';
    tagForm.value = { name: '' };
    await loadTags(selectedDevice.value.id);
  } catch (err) {
    tagErr.value = err.response?.data?.error || 'Failed to add tag';
  }
};

const loadConfigs = async (deviceId) => {
  const { data } = await fetchConfigs(deviceId);
  deviceConfigs.value = data;
};

const addConfig = async () => {
  if (!selectedDevice.value) return;
  configMsg.value = '';
  configErr.value = '';
  try {
    const parsed = JSON.parse(configForm.value.json || '{}');
    await createConfig(selectedDevice.value.id, { config: parsed });
    configMsg.value = 'Config version created';
    configForm.value = { json: '' };
    await loadConfigs(selectedDevice.value.id);
  } catch (err) {
    configErr.value = err.response?.data?.error || 'Failed to create config (check JSON)';
  }
};

const loadVisuals = async (deviceId) => {
  const { data } = await fetchVisuals(deviceId);
  deviceVisuals.value = data;
};

const addVisual = async () => {
  if (!selectedDevice.value) return;
  visualMsg.value = '';
  visualErr.value = '';
  try {
    await createVisual(selectedDevice.value.id, visualForm.value);
    visualMsg.value = 'Visual saved';
    visualForm.value = { uri: '', vtype: 'model2d', format: '' };
    await loadVisuals(selectedDevice.value.id);
  } catch (err) {
    visualErr.value = err.response?.data?.error || 'Failed to save visual';
  }
};

const loadAudit = async (reset = false) => {
  if (auditPage.value.loading) return;
  auditPage.value.loading = true;
  const params = {
    limit: auditPage.value.limit,
    offset: reset ? 0 : auditPage.value.offset
  };
  const { data } = await fetchAuditLog(params);
  auditLog.value = reset ? data : [...auditLog.value, ...data];
  auditPage.value.hasMore = data.length === auditPage.value.limit;
  auditPage.value.offset = reset ? data.length : auditPage.value.offset + data.length;
  auditPage.value.loading = false;
};

onMounted(async () => {
  if (localStorage.getItem('token')) {
    try {
      const { data } = await fetchMe();
      user.value = data.user;
      await loadDevices();
      await loadAdminLists();
      connectSocket();
    } catch (err) {
      // invalid token, ignore
      setToken('');
    }
  }
});
</script>

<style scoped>
.page {
  padding: 20px;
  max-width: 1200px;
  margin: 0 auto;
}
.header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 16px;
}
.muted {
  color: #94a3b8;
  font-size: 0.9rem;
}
.user {
  display: flex;
  gap: 12px;
  align-items: center;
}
.auth-card {
  max-width: 420px;
}
.main {
  grid-template-columns: 1fr 2fr;
}
.list {
  list-style: none;
  padding: 0;
  margin: 12px 0 0;
}
.list li {
  padding: 10px;
  border: 1px solid #1f2937;
  border-radius: 8px;
  margin-bottom: 8px;
  background: #0b1220;
}
.list li.active {
  border-color: #38bdf8;
}
.title {
  font-weight: 600;
}
.card-lite {
  background: #0b1220;
  border: 1px solid #1f2937;
  border-radius: 10px;
  padding: 12px;
}
.pill {
  background: #1d4ed8;
  color: white;
  padding: 4px 10px;
  border-radius: 999px;
  font-size: 0.85rem;
}
.section-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}
textarea {
  padding: 8px;
  border-radius: 6px;
  border: 1px solid #334155;
  background: #1e293b;
  color: #e2e8f0;
}
.error {
  color: #fca5a5;
}
.success {
  color: #34d399;
}
.small .title {
  font-weight: 500;
}
</style>
