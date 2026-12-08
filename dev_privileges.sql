-- Provisions the `qlink` database and the account the server connects with.
-- ./bootstrap runs this file, or you can run it directly:
--
--   mysql -uroot < ./dev_privileges.sql
--
-- MySQL versions
-- --------------
-- Needs MySQL 5.7.8 or newer: `CREATE USER IF NOT EXISTS` does not exist before
-- that, and on 5.5/5.6 -- what the Ubuntu 14.04 box in README.md ships -- it is
-- a syntax error, which stops ./bootstrap at its first statement (it runs under
-- `set -e`) and the schema is never loaded.  For those servers use
-- ./dev_privileges_legacy.sql; ./bootstrap picks the right file by itself.
--
-- Measured on MySQL 8.0.40 only.  5.7 and 5.5/5.6 were not measured here; what
-- is claimed for them is where the statement was introduced, nothing more.
--
-- Authentication plugin
-- ---------------------
-- The account uses whatever the server's default plugin is: caching_sha2_password
-- on MySQL 8.0, mysql_native_password on 5.7.  Nothing is forced.  Pinning
-- mysql_native_password would be a dead end -- it is deprecated in 8.0, disabled
-- by default in 8.4 and removed in 9.0.
--
-- Forcing it was never necessary: Connector/J 8.0.33, the version this project
-- builds against, does speak caching_sha2_password.  Two things it needs are
-- worth knowing, because a failure of either looks like "the password is wrong":
--
--   * TLS.  The shipped JDBC URL does not disable it, so Connector/J negotiates
--     TLS (measured: TLS_AES_256_GCM_SHA384) and authenticates over it with no
--     extra parameters.  `verifyServerCertificate`/`sslMode=VERIFY_CA` is what
--     fails against MySQL's auto-generated self-signed certificate.
--   * On a non-TLS connection the server's RSA public key is needed to send the
--     password, so `useSSL=false` without `allowPublicKeyRetrieval=true` fails
--     with "Public Key Retrieval is not allowed" on any connection that is not
--     already in the server's authentication cache.
--
-- If the server runs with skip_name_resolve=ON, a client connecting to
-- 127.0.0.1 no longer matches 'localhost' and needs its own account entry.
--
-- Re-running
-- ----------
-- The file is idempotent, and it reconciles an account that already exists with
-- a different password.  CREATE USER IF NOT EXISTS on its own would leave such
-- an account untouched and still report success, while the server kept trying
-- the password in qlink_defaults.properties; the ALTER USER below resets the
-- password on every run, so after ./bootstrap the credentials on both sides
-- agree.
--
-- The authentication plugin is deliberately not touched on an account that
-- already exists: ALTER USER ... IDENTIFIED BY changes the password in the
-- account's current plugin, so an account created by an older version of this
-- file stays on mysql_native_password.  That is harmless on 8.0 but a MySQL 8.4
-- server disables that plugin, so on such an upgrade drop the account once and
-- rerun:
--
--   DROP USER 'qlinkuser'@'localhost';
--
-- A fresh run always creates the account with the server's default plugin.
CREATE DATABASE IF NOT EXISTS `qlink`;

CREATE USER IF NOT EXISTS 'qlinkuser'@'localhost' IDENTIFIED BY 'qlinkpass';
ALTER USER 'qlinkuser'@'localhost' IDENTIFIED BY 'qlinkpass';

GRANT ALL ON `qlink`.* TO 'qlinkuser'@'localhost';
FLUSH PRIVILEGES;
COMMIT;
