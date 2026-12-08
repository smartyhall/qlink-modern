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

### Step 2: Configure database

The "bootstrap" script sets up the "qlink" database the server needs: it provisions the database and the account the server connects as, then loads `schema.sql`. **WARNING!** Running this script will *delete any previous database* and as such will invalidate any QLink disks you were using to connect to it.

### Which MySQL

The privileges file comes in two versions because MySQL changed under it, and
`bootstrap` picks one by asking the server its version:

| Server | File | Why |
| --- | --- | --- |
| MySQL 5.7.8 and newer, including 8.x | `dev_privileges.sql` | `CREATE USER IF NOT EXISTS` arrived in 5.7.8; MySQL 8.0 removed the older `GRANT ... IDENTIFIED BY` form |
| MySQL 5.7.0-5.7.7, and 5.5/5.6 (Ubuntu 14.04's `mysql-server`) | `dev_privileges_legacy.sql` | 5.7.0-5.7.7 predate `CREATE USER IF NOT EXISTS`; the original `GRANT ... IDENTIFIED BY` statement still works there and on 5.5/5.6, and 8.0 rejects it |

The boundary is the patch level, so `bootstrap` compares major, minor and patch.

Both files create `qlinkuser`@`localhost` with the password in
`qlink_defaults.properties`, and both reset that password if the account already
exists with a different one, so re-running `bootstrap` leaves working credentials
rather than an unusable account. Neither file names an authentication plugin: the
account takes the server's default (`caching_sha2_password` on 8.0,
`mysql_native_password` on 5.7). `bootstrap` prints the plugin before and after
provisioning, then tries the password against the server, so the plugin and the
credentials are observed rather than assumed. The bundled Connector/J 8.0.33
speaks `caching_sha2_password` over TLS with no extra JDBC parameters.

Measured on MySQL 8.0.40 only. 5.5, 5.6 and 5.7 were not available here: for them
the only claim is the version in which each statement was introduced.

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
