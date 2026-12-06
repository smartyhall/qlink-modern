CREATE DATABASE IF NOT EXISTS `qlink`;

-- MySQL 8 removed the combined GRANT ... IDENTIFIED BY form, so the original
-- single statement fails there:
--   ERROR 1064 (42000) at line 3: ... near 'IDENTIFIED BY 'qlinkpass'' at line 1
-- The account is created first and granted afterwards, which both MySQL 5.x and
-- 8.x accept. mysql_native_password is named explicitly because the Connector/J
-- bundled with this server does not negotiate caching_sha2_password.
CREATE USER IF NOT EXISTS 'qlinkuser'@'localhost'
  IDENTIFIED WITH mysql_native_password BY 'qlinkpass';

GRANT ALL ON `qlink`.* TO 'qlinkuser'@'localhost';
FLUSH PRIVILEGES;
COMMIT;
