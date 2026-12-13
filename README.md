# Q-Link Reloaded

## Deployment instructions

These have only really been tested on Ubuntu 14.04, but they should generalize readily to other environments.

### Step 1: Install prerequisites

On Ubuntu, you can do this with the command

```
apt-get install openjdk-7-jdk maven mysql-server nodejs
```

Elsewhere, you will need:

 * A Java development kit
 * Maven installed
 * MySQL installed and running with default configuration
 * node.js installed

### Step 2: Configure database (a new server only)

The "bootstrap" script prepares a **new** installation: it provisions the `qlink`
database and the account the server connects as, then loads `schema.sql`.
`schema.sql` starts with `DROP TABLE IF EXISTS`, so it destroys every table — every
account, message and room row — already in the database.

**Do not run `bootstrap` against a database that holds data.** It is first-time setup,
not a migration, an upgrade or a repair step, and no option makes it preserve existing
accounts. `bootstrap` refuses whenever the `qlink` database holds **any** table, not
only rows in `accounts`: an installation with an empty `accounts` table and messages,
boards or a room log beside it is still somebody's data. It also refuses when it cannot
inspect the database, or when a table answers with something that is not a row count —
a failed inspection does not prove the database is empty. The guard runs before the
privileges file, so a refused bootstrap leaves the server as it found it: no database
created, no account created or altered, no table written. `QLINK_REINIT=1 ./bootstrap`
is the only override, for a deliberate rebuild of a disposable database.

On an existing installation, apply only the privileges file, which changes no table.
Use the one for the server's version (see "Which MySQL" below):

```
mysql -uroot < ./dev_privileges.sql         # MySQL 5.7.8 and newer, including 8.x
mysql -uroot < ./dev_privileges_legacy.sql  # MySQL 5.5, 5.6, 5.7.0-5.7.7
```

That is also the right command after a MySQL upgrade, because it recreates or reconciles
the account and leaves the data alone. Notes on a database that already exists: make a
backup first (`mysqldump qlink > qlink-backup.sql`), and if the account was created by an
older version of this file, see the plugin section of `dev_privileges.sql`.

### Which MySQL

The privileges file comes in two versions because MySQL changed under it, and
`bootstrap` picks one by asking the server its version:

| Server | File | Why |
| --- | --- | --- |
| MySQL 5.7.8 and newer, including 8.x | `dev_privileges.sql` | `CREATE USER IF NOT EXISTS` arrived in 5.7.8; MySQL 8.0 removed the older `GRANT ... IDENTIFIED BY` form |
| MySQL 5.7.0-5.7.7, and 5.5/5.6 (Ubuntu 14.04's `mysql-server`) | `dev_privileges_legacy.sql` | 5.7.0-5.7.7 predate `CREATE USER IF NOT EXISTS`; the original `GRANT ... IDENTIFIED BY` statement still works there and on 5.5/5.6, and 8.0 rejects it |

The boundary is the patch level, so `bootstrap` compares major, minor and patch.

Both files create the `qlink` database and `qlinkuser`@`localhost` with the password
in `qlink_defaults.properties`, and both reset that password if the account already
exists with a different one, so re-running `bootstrap` leaves working credentials
rather than an unusable account. Neither file names an authentication plugin, and the
plugin depends on whether the account already exists:

* **New account.** It takes the server's default: `caching_sha2_password` on 8.0,
  `mysql_native_password` on 5.7.
* **Existing account.** It keeps the plugin it already has. `ALTER USER ... IDENTIFIED BY`
  changes the password in the current plugin; it does not move the account onto the
  server default. An account created by the original `GRANT ... IDENTIFIED BY` statement
  therefore stays on `mysql_native_password` on 8.0 until it is moved on purpose (see
  the plugin section of `dev_privileges.sql`).

`bootstrap` prints the plugin before and after
provisioning, then tries the password against the server, so the plugin and the
credentials are observed rather than assumed. The bundled Connector/J 8.0.33
speaks `caching_sha2_password` over TLS with no extra JDBC parameters.

Measured on MySQL 8.0.40 only, including the complete first-time path from an empty
data directory: `bootstrap` creates the database and the account, prints the plugin,
checks the password, then loads `schema.sql`, and the server connects with the bundled
Connector/J afterwards. 5.5, 5.6 and 5.7 were not available here: for them the only
claim is the version in which each statement was introduced. `dev_privileges_legacy.sql`
is never chosen by an 8.0 server (it uses the removed `GRANT ... IDENTIFIED BY` form),
so its `CREATE DATABASE` line is checked by reading it, not by running it.

The Docker entry point (`dockerrun`) does not use this script and applies `schema.sql`
on every container start, which destroys an existing database. That behaviour is
documented in the entry point itself and is deliberately not changed here.

The plugin lifecycle above is from the MySQL manual and release notes, not from a
measurement here: `caching_sha2_password` became the 8.0 default and needs a secure
connection or RSA key exchange (manual 8.4.1.2); `mysql_native_password` is deprecated
as of 8.0.34, disabled by default in 8.4 and removed in 9.0 (manual 8.4.1.1; 8.4.0
release notes); `CREATE USER … IF NOT EXISTS` arrived in 5.7.8 (5.7.8 release notes,
WL#8540). What was measured on 8.0.40 is narrower and is recorded in the file headers:
the account is created on a fresh datadir, its password is reconciled on an existing
one, the account lands on `caching_sha2_password`, and Connector/J 8.0.33 authenticates
over TLS (`TLS_AES_256_GCM_SHA384`) with no extra JDBC parameters.

### Step 3: Build

There's a "package" script that does this, or you can just type

```
mvn package
```

### Step 4: Run

There's a "run" script, or you can also fire up the executable jar file produced in the "target" directory.

If you want to play with the "wafer-thin" Habitat proxy, you will need to first run

```
nodejs src/fake_server/wafer.js
```

### Step 5: Connect with QLink!

You're now running Q-Link Reloaded listening on port 5190. You should be able to point your Commodore 64 client at that port and then do your normal Q-Link connection techniques.
