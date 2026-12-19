'use strict';

const byId = (id) => document.getElementById(id);
const limit = 16 * 1024 * 1024;
let snapshot;
let shown = 50;

function parseBackup(text) {
  const file = JSON.parse(text);
  if (file?.format !== 'money-tracker-backup' || file.version !== 1 || file.schema !== 3) {
    throw new Error('Choose a Money Tracker JSON backup from Android.');
  }
  const rows = file.tables;
  if (![rows?.wallets, rows?.entries, rows?.app_settings].every(Array.isArray)) {
    throw new Error('This backup is missing ledger data.');
  }
  const wallets = new Map();
  for (const wallet of rows.wallets) {
    if (typeof wallet?.id !== 'string' || typeof wallet.name !== 'string' ||
        ![0, 1].includes(wallet.archived) || wallets.has(wallet.id)) {
      throw new Error('This backup contains invalid wallets.');
    }
    wallets.set(wallet.id, { name: wallet.name, archived: wallet.archived, balance: 0n });
  }
  const ids = new Set();
  const entries = [];
  for (const row of rows.entries) {
    const transfer = row?.kind === 'transfer';
    if (typeof row?.id !== 'string' || ids.has(row.id) ||
        !['expense','income','transfer'].includes(row.kind) ||
        !Number.isSafeInteger(row.amount) || row.amount <= 0 || row.amount > 900000000000000 ||
        !wallets.has(row.wallet_id) ||
        (transfer ? !wallets.has(row.destination_id) || row.destination_id === row.wallet_id
                  : row.destination_id !== null) ||
        typeof row.title !== 'string' || !Number.isSafeInteger(row.occurred_at) ||
        Math.abs(row.occurred_at) > 8640000000000000 ||
        (row.deleted_at !== null && !Number.isSafeInteger(row.deleted_at))) {
      throw new Error('This backup contains invalid transactions.');
    }
    ids.add(row.id);
    if (row.deleted_at !== null) continue;
    const amount = BigInt(row.amount);
    const wallet = wallets.get(row.wallet_id);
    const destination = wallets.get(row.destination_id);
    wallet.balance += row.kind === 'income' ? amount : -amount;
    if (destination) destination.balance += amount;
    entries.push({ date: new Date(row.occurred_at), title: row.title, kind: row.kind,
      amount, wallet: destination ? `${wallet.name} → ${destination.name}` : wallet.name });
  }
  entries.sort((a,b) => b.date - a.date);
  const code = rows.app_settings.find((row) => row?.key === 'currency')?.value;
  return { wallets, entries, currency: typeof code === 'string' && /^[A-Z]{3}$/.test(code) ? code : 'PHP' };
}

function money(minor) {
  const sign = minor < 0n ? '−' : '';
  const absolute = minor < 0n ? -minor : minor;
  return `${sign}${snapshot.currency} ${(absolute / 100n).toLocaleString()}.${String(absolute % 100n).padStart(2,'0')}`;
}

function renderOverview() {
  const now = new Date();
  let income = 0n, spent = 0n;
  for (const entry of snapshot.entries) {
    if (entry.date.getFullYear() !== now.getFullYear() || entry.date.getMonth() !== now.getMonth()) continue;
    if (entry.kind === 'income') income += entry.amount;
    if (entry.kind === 'expense') spent += entry.amount;
  }
  const wallets = [...snapshot.wallets.values()];
  byId('balance').textContent = money(wallets.reduce((sum, wallet) => sum + wallet.balance, 0n));
  byId('monthly').textContent = `This month: ${money(income)} income · ${money(spent)} spent`;
  const items = wallets.filter((wallet) => !wallet.archived).map((wallet) => {
    const row = document.createElement('li');
    const name = document.createElement('span');
    const balance = document.createElement('strong');
    name.textContent = wallet.name;
    balance.textContent = money(wallet.balance);
    row.append(name, balance);
    return row;
  });
  byId('wallets').replaceChildren(...items);
  renderEntries();
}

function renderEntries() {
  if (!snapshot) return;
  const query = byId('search').value.trim().toLowerCase();
  const matches = snapshot.entries.filter((entry) =>
    `${entry.title} ${entry.wallet} ${entry.kind}`.toLowerCase().includes(query));
  const rows = matches.slice(0, shown).map((entry) => {
    const row = document.createElement('tr');
    for (const value of [entry.date.toLocaleDateString(), entry.title, entry.wallet,
      entry.kind, money(entry.kind === 'expense' ? -entry.amount : entry.amount)]) {
      row.insertCell().textContent = value;
    }
    return row;
  });
  byId('entries').replaceChildren(...rows);
  byId('count').textContent = matches.length ? `Showing ${rows.length} of ${matches.length}` : 'No matching transactions.';
  byId('more').hidden = matches.length <= shown;
}

let loadId = 0;
byId('backup').addEventListener('change', async (event) => {
  const file = event.target.files[0];
  event.target.value = '';
  if (!file) return;
  const request = ++loadId;
  try {
    if (file.size > limit) throw new Error('Choose a backup smaller than 16 MB.');
    const data = parseBackup(await file.text());
    if (request !== loadId) return;
    snapshot = data;
    shown = 50;
    byId('search').value = '';
    renderOverview();
    byId('view').hidden = false;
    byId('source').textContent = file.name;
    byId('status').textContent = 'Backup snapshot · View only · Data stays in this tab';
  } catch (error) {
    if (request === loadId) byId('status').textContent =
      `Could not open backup. ${error instanceof SyntaxError ? 'The file is not valid JSON.' : error.message}`;
  }
});
byId('search').addEventListener('input', () => { shown = 50; renderEntries(); });
byId('more').addEventListener('click', () => { shown += 50; renderEntries(); });

const liveToken = location.protocol === 'https:' ? location.hash.slice(1) : '';
if (liveToken) {
  document.querySelector('.picker').hidden = true;
  byId('source').textContent = 'Live from your phone';
  byId('status').textContent = 'Connecting…';
  async function refresh() {
    try {
      const response = await fetch('/live', {
        headers: { Authorization: `Bearer ${liveToken}` },
        cache: 'no-store',
        signal: AbortSignal.timeout(5000),
      });
      if (!response.ok) throw new Error('Connection unavailable.');
      snapshot = parseBackup(await response.text());
      renderOverview();
      byId('view').hidden = false;
      byId('status').textContent = 'Live · Read-only';
    } catch {
      byId('status').textContent = snapshot
        ? 'Disconnected · Showing the last update'
        : 'Could not connect. Open the current link from your phone.';
    } finally {
      setTimeout(refresh, 2500);
    }
  }
  refresh();
}
