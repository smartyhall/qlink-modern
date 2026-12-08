-- MySQL 5.5/5.6 provisioning path, run instead of dev_privileges.sql on servers
-- older than 5.7.  ./bootstrap chooses between the two by asking the server its
-- version; this file is the project's original provisioning statement.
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
-- Not measured: no MySQL 5.5/5.6 server was available.  The statement is the
-- project's original, unmodified.
GRANT ALL ON `qlink`.* TO 'qlinkuser'@'localhost' IDENTIFIED BY 'qlinkpass';
FLUSH PRIVILEGES;
COMMIT;
