CREATE TABLE wallets (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  currency TEXT NOT NULL DEFAULT 'PHP' CHECK (currency = 'PHP'),
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0,1))
);

CREATE TABLE categories (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('expense', 'income')),
  parent_id TEXT REFERENCES categories(id),
  archived INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0,1))
);

CREATE TABLE entries (
  id TEXT NOT NULL PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('expense', 'income', 'transfer')),
  wallet_id TEXT NOT NULL REFERENCES wallets(id),
  destination_id TEXT REFERENCES wallets(id),
  amount INTEGER NOT NULL CHECK (amount > 0 AND amount <= 900000000000000),
  title TEXT NOT NULL,
  occurred_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  deleted_at INTEGER,
  CHECK ((kind = 'transfer' AND destination_id IS NOT NULL AND destination_id != wallet_id)
      OR (kind != 'transfer' AND destination_id IS NULL))
);

CREATE TABLE entry_items (
  id TEXT NOT NULL PRIMARY KEY,
  entry_id TEXT NOT NULL REFERENCES entries(id),
  name TEXT NOT NULL,
  amount INTEGER NOT NULL CHECK (amount > 0),
  category_id TEXT REFERENCES categories(id)
);

CREATE INDEX entries_by_date ON entries(occurred_at);
CREATE INDEX items_by_entry ON entry_items(entry_id);

-- Outbox and domain writes share one SQLite transaction. Sync is not enabled yet.
CREATE TABLE local_changes (
  sequence INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  mutation_id TEXT NOT NULL UNIQUE,
  entity_id TEXT NOT NULL,
  operation TEXT NOT NULL CHECK (operation IN ('create', 'update', 'delete')),
  created_at INTEGER NOT NULL
);

-- Local convenience settings; actual spending always lives in entries/items.
CREATE TABLE quick_expense_presets (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 60),
  amount INTEGER NOT NULL CHECK (amount > 0 AND amount <= 900000000000000),
  wallet_id TEXT NOT NULL REFERENCES wallets(id),
  category_id TEXT REFERENCES categories(id)
);

CREATE TABLE app_settings (
  "key" TEXT NOT NULL PRIMARY KEY,
  "value" TEXT NOT NULL
);
