#!/bin/bash

# Regression tests for the schema guard in ./bootstrap (baseline server).
#
# The guard decides whether `bootstrap` may load schema.sql, which starts with
# DROP TABLE IF EXISTS.  Getting that decision wrong destroys data, so each case
# below builds a throwaway directory with a stub `mysql` that answers the guard's
# queries from a scenario, runs ./bootstrap there, and checks three things:
#
#   * the exit status,
#   * whether schema.sql was loaded at all (the stub records that), and
#   * whether the privileges file ran (the stub records that too).
#
# The last check is the ordering one: a refused bootstrap must not create the
# database or reset the account's password, so the privileges file may only run
# when the schema is loaded.  Every case asserts that equality.
#
# No MySQL server and no real database is involved, so this runs anywhere bash
# runs.  The cases are the two ways an inspection can go wrong (the query fails,
# and the query answers with something that is not a number) and the two ways a
# database can hold data (accounts present, and an empty accounts table with
# messages beside it).
#
#   bash bootstrap-guard.test.sh
#
# The same file exists in the qlink-modern fork, which runs the same guard.

set -u

here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failures=0
run=0

stub_mysql() {
  cat > "$1" <<'STUB'
#!/bin/bash
# Stub `mysql` for the guard tests: deterministic answers, no server.
sql=""
while [ $# -gt 0 ]; do
  case "$1" in
    -e) sql="$2"; shift 2 ;;
    -Dqlink) printf 'schema loaded\n' >> "$QL_MARKER"; exit 0 ;;
    *) shift ;;
  esac
done

# No -e: this is `mysql -uroot < ./dev_privileges*.sql`, the provisioning step.
# Keep what it was handed, so the test can see whether it ran and which file it was.
if [ -z "$sql" ]; then
  cat > "$QL_PRIV"
  exit 0
fi

case "$sql" in
  "SELECT VERSION()") echo "${QL_VERSION:-8.0.40}"; exit 0 ;;
  *"FROM mysql.user"*) echo "caching_sha2_password"; exit 0 ;;
  *"SELECT 1"*) exit 0 ;;
  *"information_schema.tables"*)
    case "$QL_SCENARIO" in
      inspect-fails) echo "stub: information_schema is unreadable" >&2; exit 1 ;;
      no-schema) exit 0 ;;
      empty|partial|populated|unreadable|bad-count) printf 'accounts\nmessages\n'; exit 0 ;;
      # Windows' mysql client ends each row with CRLF; the guard has to strip the
      # CR, or the name it builds is not the table it names.
      crlf) printf 'accounts\r\nmessages\r\n'; exit 0 ;;
      *) echo "stub: unknown scenario $QL_SCENARIO" >&2; exit 1 ;;
    esac ;;
  *"SELECT COUNT(*) FROM"*)
    table=$(printf '%s' "$sql" | sed -n 's/.*`qlink`\.`\([^`]*\)`.*/\1/p')
    case "$QL_SCENARIO:$table" in
      empty:*) echo 0 ;;
      crlf:*) echo 0 ;;
      partial:accounts) echo 0 ;;
      partial:messages) echo 3 ;;
      populated:accounts) echo 1 ;;
      populated:*) echo 0 ;;
      unreadable:accounts) echo 0 ;;
      unreadable:*) echo "stub: table is unreadable" >&2; exit 1 ;;
      bad-count:accounts) echo 0 ;;
      bad-count:*) echo "unknown" ;;
      *) echo 0 ;;
    esac
    exit 0 ;;
  *) exit 0 ;;
esac
STUB
  chmod +x "$1"
}

prepare() {
  run=$((run + 1))
  dir="$work/case$run"
  mkdir -p "$dir/bin"
  cp "$here/bootstrap" "$dir/bootstrap"
  cp "$here/dev_privileges.sql" "$dir/dev_privileges.sql"
  cp "$here/dev_privileges_legacy.sql" "$dir/dev_privileges_legacy.sql"
  printf 'DROP TABLE IF EXISTS accounts;\n' > "$dir/schema.sql"
  stub_mysql "$dir/bin/mysql"
  marker="$dir/schema-loaded.txt"
  : > "$marker"
  priv="$dir/privileges-applied.txt"
  : > "$priv"
}

# expect <scenario> <expected exit> <schema loaded?> <text in output> [extra env...]
expect() {
  scenario=$1
  want_status=$2
  want_schema=$3
  want_text=$4
  shift 4
  prepare
  output=$(cd "$dir" && env PATH="$dir/bin:$PATH" QL_SCENARIO="$scenario" \
             QL_MARKER="$marker" QL_PRIV="$priv" "$@" bash "$dir/bootstrap" 2>&1)
  status=$?
  loaded=no
  [ -s "$marker" ] && loaded=yes
  provisioned=no
  [ -s "$priv" ] && provisioned=yes
  printf '%-40s exit=%d schema_loaded=%s privileges_applied=%s\n' \
    "$scenario" "$status" "$loaded" "$provisioned"
  if [ "$status" -ne "$want_status" ]; then
    printf '  FAIL: expected exit %d, got %d\n' "$want_status" "$status"
    printf '  output: %s\n' "$output"
    failures=$((failures + 1))
    return
  fi
  if [ "$loaded" != "$want_schema" ]; then
    printf '  FAIL: expected schema_loaded=%s, got %s\n' "$want_schema" "$loaded"
    failures=$((failures + 1))
    return
  fi
  # The guard runs before the privileges file, so provisioning happens if and only
  # if schema.sql is loaded.  A refusal that already reset the account password
  # would show up here as provisioned=yes with schema_loaded=no.
  if [ "$provisioned" != "$loaded" ]; then
    printf '  FAIL: schema_loaded=%s but privileges_applied=%s; the guard ran after provisioning\n' \
      "$loaded" "$provisioned"
    failures=$((failures + 1))
    return
  fi
  case "$output" in
    *"$want_text"*) ;;
    *)
      printf '  FAIL: output did not contain %s\n' "$want_text"
      printf '  output: %s\n' "$output"
      failures=$((failures + 1)) ;;
  esac
}

# A database that cannot be inspected is not an empty database.
expect inspect-fails 1 no "could not be inspected"
# A table whose row count cannot be read is not an empty table.
expect unreadable 1 no "could not count rows in qlink.messages"
# An answer that is not a number says nothing about the row count.
expect bad-count 1 no "instead of a row count"
# Empty accounts table, three messages beside it: still somebody's data.
expect partial 1 no "2 table(s) and 3 row(s)"
# Empty accounts table and nothing else: bootstrap is still not an upgrade path,
# and silently recreating an initialised schema hides that the state was there.
expect empty 1 no "2 table(s) and 0 row(s)"
# CRLF-terminated table names are still table names (Windows mysql client).
expect crlf 1 no "2 table(s) and 0 row(s)"
# Rows present, no override.
expect populated 1 no "2 table(s) and 1 row(s)"
# Rows present, explicit override: the only way through.
expect populated 0 yes "MySQL 8.0.40" QLINK_REINIT=1
# Nothing in the database at all: the one case bootstrap is for.
expect no-schema 0 yes "MySQL 8.0.40"

# Which privileges file the version boundary selects, and that the file it selects
# is the one the server can run.  No database is involved: the stub records the
# file's text.  These cases cover the 5.7.0-5.7.7 hole that a major.minor test
# would send to the 8.0-shaped file.
expect_privileges_file() {
  want_version=$1
  want_marker=$2
  prepare
  output=$(cd "$dir" && env PATH="$dir/bin:$PATH" QL_SCENARIO=no-schema \
             QL_VERSION="$want_version" QL_MARKER="$marker" QL_PRIV="$priv" \
             bash "$dir/bootstrap" 2>&1)
  status=$?
  printf '%-40s exit=%d\n' "version $want_version" "$status"
  if [ "$status" -ne 0 ]; then
    printf '  FAIL: expected exit 0, got %d\n' "$status"
    printf '  output: %s\n' "$output"
    failures=$((failures + 1))
    return
  fi
  # The legacy file must create the database: GRANT alone does not, and the schema
  # load below it runs `mysql -Dqlink`.
  if ! grep -Fq 'CREATE DATABASE IF NOT EXISTS `qlink`;' "$priv"; then
    printf '  FAIL: applied file does not create the qlink database\n'
    failures=$((failures + 1))
    return
  fi
  if ! grep -Fq "$want_marker" "$priv"; then
    printf '  FAIL: applied file does not contain %s\n' "$want_marker"
    failures=$((failures + 1))
    return
  fi
}

expect_privileges_file 5.6.51 "IDENTIFIED BY 'qlinkpass'"
expect_privileges_file 5.7.7 "IDENTIFIED BY 'qlinkpass'"
expect_privileges_file 5.7.8 "CREATE USER IF NOT EXISTS"
expect_privileges_file 8.0.40 "CREATE USER IF NOT EXISTS"

if [ "$failures" -ne 0 ]; then
  printf '\n%d case(s) failed\n' "$failures"
  exit 1
fi
printf '\nall %d cases passed\n' "$run"
