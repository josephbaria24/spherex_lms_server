/**
 * Hold or auto-release course certificates.
 * Applied before the API starts so the app role does not need ALTER privilege.
 * @type {import('node-pg-migrate').MigrationBuilder}
 */
exports.shorthands = undefined;

/** @param {import('node-pg-migrate').MigrationBuilder} pgm */
exports.up = (pgm) => {
  pgm.sql(`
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
  `);
};

/** @param {import('node-pg-migrate').MigrationBuilder} pgm */
exports.down = (pgm) => {
  pgm.sql(`
    DROP TABLE IF EXISTS certificate_release_settings;
    ALTER TABLE certificates DROP COLUMN IF EXISTS status;
  `);
};
