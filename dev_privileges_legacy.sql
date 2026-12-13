-- Provisioning path for MySQL older than 5.7.8, run instead of
-- dev_privileges.sql.  ./bootstrap chooses between the two by asking the server
-- its version.
--
-- The boundary is 5.7.8, not 5.7: 5.7.0-5.7.7 predate CREATE USER IF NOT EXISTS,
-- while this GRANT ... IDENTIFIED BY form still works on them and on 5.5/5.6.
--
-- Why two files: MySQL 8.0 removed `GRANT ... IDENTIFIED BY`, so this form is a
-- syntax error there, and `CREATE USER IF NOT EXISTS` (the form in
-- dev_privileges.sql) does not exist before MySQL 5.7.8.  There is no single
-- SQL file that works on both.
--
-- The statement creates the account when it is missing and sets its password
-- when it already exists, which is the same reconciliation dev_privileges.sql
-- performs with ALTER USER.
--
-- CREATE DATABASE is here, as it was in the project's original dev_privileges.sql:
-- GRANT ... ON `qlink`.* records a database-level privilege but does not create the
-- database, so without this line the schema load (`mysql -Dqlink`) fails on a new
-- server.  MySQL 8's file has the same statement.
--
-- It does not choose a plugin, either: on 5.x the account lands on the plugin the
-- server uses for this form, which is mysql_native_password on every 5.x server.
-- That is correct there, and it is the reason an account carried over to 8.4 can
-- need the move described in dev_privileges.sql.
--
-- Not measured: no MySQL 5.5/5.6/5.7 server was available.  CREATE DATABASE and
-- the GRANT are the project's original statements, unmodified.
CREATE DATABASE IF NOT EXISTS `qlink`;

GRANT ALL ON `qlink`.* TO 'qlinkuser'@'localhost' IDENTIFIED BY 'qlinkpass';
FLUSH PRIVILEGES;
COMMIT;
