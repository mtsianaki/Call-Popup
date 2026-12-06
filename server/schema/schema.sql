PRAGMA journal_mode=WAL;
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL DEFAULT '',
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS extensions (
    extension TEXT PRIMARY KEY,
    pbx_name TEXT NOT NULL DEFAULT '',
    display_name TEXT NOT NULL DEFAULT '',
    enabled INTEGER NOT NULL DEFAULT 1 CHECK(enabled IN (0,1)),
    present INTEGER NOT NULL DEFAULT 1 CHECK(present IN (0,1)),
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS devices (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    extension TEXT NOT NULL UNIQUE REFERENCES extensions(extension) ON DELETE CASCADE,
    owner_name TEXT NOT NULL DEFAULT '',
    computer_name TEXT NOT NULL DEFAULT '',
    ip_address TEXT NOT NULL,
    token_hash TEXT NOT NULL UNIQUE,
    active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
    last_seen_at TEXT NOT NULL DEFAULT '',
    service_seen_at TEXT NOT NULL DEFAULT '',
    service_computer_name TEXT NOT NULL DEFAULT '',
    service_version TEXT NOT NULL DEFAULT '',
    service_ui_running INTEGER NOT NULL DEFAULT 0 CHECK(service_ui_running IN (0,1)),
    service_error TEXT NOT NULL DEFAULT '',
    last_ack_id INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Deployment-created client tokens are kept separate from manually issued tokens.
CREATE TABLE IF NOT EXISTS device_deployment_tokens (
    device_id INTEGER PRIMARY KEY REFERENCES devices(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS queues (
    queue_name TEXT PRIMARY KEY,
    display_name TEXT NOT NULL DEFAULT '',
    queue_type TEXT NOT NULL DEFAULT 'auto' CHECK(queue_type IN ('auto','issabel','busy_assistant')),
    target_extension TEXT NOT NULL DEFAULT '',
    enabled INTEGER NOT NULL DEFAULT 1 CHECK(enabled IN (0,1)),
    last_seen_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS queue_members (
    queue_name TEXT NOT NULL,
    extension TEXT NOT NULL,
    interface TEXT NOT NULL DEFAULT '',
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(queue_name, extension)
);

CREATE TABLE IF NOT EXISTS call_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    event_key TEXT NOT NULL UNIQUE,
    call_id TEXT NOT NULL,
    extension TEXT NOT NULL,
    status TEXT NOT NULL,
    caller_number TEXT NOT NULL DEFAULT '',
    caller_name TEXT NOT NULL DEFAULT '',
    queue_name TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_call_events_extension_id
    ON call_events(extension, id);
CREATE INDEX IF NOT EXISTS idx_call_events_created
    ON call_events(created_at);
CREATE INDEX IF NOT EXISTS idx_queue_members_extension
    ON queue_members(extension);

CREATE TABLE IF NOT EXISTS service_status (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL DEFAULT '',
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO settings(key,value) VALUES('busy_queue_prefix','9');
INSERT OR IGNORE INTO settings(key,value) VALUES('events_enabled','1');
INSERT OR IGNORE INTO settings(key,value) VALUES('extension_sync_requested','');
INSERT OR IGNORE INTO service_status(key,value) VALUES('ami_connected','0');
INSERT OR IGNORE INTO service_status(key,value) VALUES('last_event_at','');
INSERT OR IGNORE INTO service_status(key,value) VALUES('last_extension_sync','');
INSERT OR IGNORE INTO service_status(key,value) VALUES('last_queue_sync','');
INSERT OR IGNORE INTO service_status(key,value) VALUES('queue_sync_error','');
