#!/bin/bash
# Apply certificate hold columns as the database owner, then grant the API role.
# The API user cannot ALTER existing tables on production.
set -euo pipefail
cd /opt/spherex/lms-server

DB_NAME=$(node -r dotenv/config -e 'const u=new URL(process.env.DATABASE_URL); process.stdout.write(u.pathname.replace(/^\//, ""))')
DB_USER=$(node -r dotenv/config -e 'const u=new URL(process.env.DATABASE_URL); process.stdout.write(decodeURIComponent(u.username))')
echo "db=$DB_NAME user=$DB_USER"

sudo -u postgres psql -d "$DB_NAME" -v ON_ERROR_STOP=1 <<SQL
ALTER TABLE certificates
  ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'released';

CREATE TABLE IF NOT EXISTS certificate_release_settings (
  id         SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  hold_first BOOLEAN NOT NULL DEFAULT false,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO certificate_release_settings (id, hold_first)
VALUES (1, false)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE certificate_release_settings OWNER TO "${DB_USER}";
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE certificate_release_settings TO "${DB_USER}";
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE certificates TO "${DB_USER}";

INSERT INTO pgmigrations (name, run_on)
SELECT '1753830000000_certificate_hold', NOW()
WHERE NOT EXISTS (
  SELECT 1 FROM pgmigrations WHERE name = '1753830000000_certificate_hold'
);
SQL

echo certificate-hold-db-ok
