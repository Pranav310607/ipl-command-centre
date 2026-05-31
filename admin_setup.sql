-- ============================================================
-- IPL Admin Tables Setup
-- Run AFTER importing ipldb.sql:
--   mysql -u root -p IPL_DB < admin_setup.sql
-- ============================================================

USE IPL_DB;

-- Admin users table
-- password_hash stores Werkzeug bcrypt hashes (up to 256 chars)
CREATE TABLE IF NOT EXISTS Admin (
    admin_id        INT             AUTO_INCREMENT PRIMARY KEY,
    username        VARCHAR(50)     NOT NULL UNIQUE,
    password_hash   VARCHAR(256)    NOT NULL COMMENT 'Werkzeug generate_password_hash (bcrypt)',
    role            ENUM('admin','superadmin') DEFAULT 'admin',
    is_active       TINYINT(1)      DEFAULT 1,
    last_login      DATETIME        DEFAULT NULL,
    created_at      TIMESTAMP       DEFAULT CURRENT_TIMESTAMP
);

-- Admin sessions table
CREATE TABLE IF NOT EXISTS Admin_Session (
    session_id      VARCHAR(64)     PRIMARY KEY,
    admin_id        INT             NOT NULL,
    expires_at      DATETIME        NOT NULL,
    ip_address      VARCHAR(45)     DEFAULT NULL,
    created_at      TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (admin_id) REFERENCES Admin(admin_id) ON DELETE CASCADE
);

-- Audit log table
CREATE TABLE IF NOT EXISTS Audit_Log (
    log_id          INT             AUTO_INCREMENT PRIMARY KEY,
    admin_id        INT,
    admin_name      VARCHAR(50),
    action          VARCHAR(20)     NOT NULL,
    table_name      VARCHAR(50),
    record_id       VARCHAR(50)     DEFAULT NULL,
    old_values      TEXT            DEFAULT NULL,
    new_values      TEXT            DEFAULT NULL,
    note            TEXT            DEFAULT NULL,
    ip_address      VARCHAR(45)     DEFAULT NULL,
    created_at      TIMESTAMP       DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (admin_id) REFERENCES Admin(admin_id) ON DELETE SET NULL
);

-- ============================================================
-- Default admin user
-- Username : admin
-- Password : admin123
-- ⚠️  CHANGE THIS PASSWORD immediately after first login via
--     POST /api/admin/change-password
-- The hash below was generated with Werkzeug generate_password_hash('admin123')
-- ============================================================
INSERT IGNORE INTO Admin (username, password_hash, role)
VALUES (
    'admin',
    'pbkdf2:sha256:600000$placeholder$change_this_via_setup_admin_endpoint',
    'superadmin'
);

-- Note: After running this file, hit http://localhost:5000/api/setup-admin
-- in your browser once — it will regenerate the hash correctly using Python.

SELECT 'Setup complete. Visit /api/setup-admin to finalize.' AS status;
