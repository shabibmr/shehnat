#!/usr/bin/env python3
"""A09 isolated two-cluster restore regression. Synthetic fixtures only.

No connection strings, external hosts, existing databases or credentials are accepted.
Run as an unprivileged local user with PostgreSQL 17 or 18 server/client binaries.
This is not an operator backup or a full SHEHNAT schema restore.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile
from contextlib import contextmanager

DB = "shehnat_disposable_a09"
PORT = "5432"
TOOLS = ("initdb", "pg_ctl", "postgres", "psql", "pg_dump", "pg_restore")


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def digest(path):
    require(path.is_file() and not path.is_symlink(), "invalid archive")
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def verify_archive(path, expected):
    require(re.fullmatch(r"[0-9a-f]{64}", expected) is not None,
            "invalid expected digest")
    require(digest(path) == expected, "archive checksum mismatch")


def expect_rejection(operation, message):
    try:
        operation()
    except RuntimeError as exc:
        require(str(exc) == message, "unexpected rejection")
    else:
        raise RuntimeError("expected rejection did not occur")


def environment(home, bin_dir, password=None):
    env = {"PATH": str(bin_dir) + ":/usr/bin:/bin", "LC_ALL": "C",
           "HOME": str(home), "PGPASSFILE": "/dev/null",
           "PGSERVICEFILE": "/dev/null"}
    if password is not None:
        env["PGPASSWORD"] = password
    return env


def invoke(bin_dir, home, tool, args, sql=None, password=None, rejection=None):
    require(tool in TOOLS, "unknown executable")
    result = subprocess.run(
        [str(bin_dir / tool), *map(str, args)], input=sql, text=True,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        env=environment(home, bin_dir, password), timeout=120,
        umask=0o077, check=False,
    )
    # Never emit raw subprocess diagnostics: SQL or authentication material may
    # appear in them. Expected failures must match the specific rejection.
    if rejection is not None:
        require(result.returncode != 0 and rejection in result.stderr,
                tool + " did not produce expected rejection")
        return ""
    require(result.returncode == 0, tool + " failed")
    return result.stdout.strip()


def binary_major(bin_dir, home):
    versions = []
    for tool in TOOLS:
        require((bin_dir / tool).is_file(), "missing executable: " + tool)
        output = invoke(bin_dir, home, tool, ["--version"])
        match = re.search(r"\b(17|18)\.\d+\b", output)
        require(match is not None, "PostgreSQL 17 or 18 required: " + tool)
        versions.append(int(match.group(1)))
    require(len(set(versions)) == 1, "mixed PostgreSQL major versions")
    return versions[0]


class Cluster:
    def __init__(self, root, bin_dir):
        self.root = root
        self.bin_dir = bin_dir
        root.mkdir(mode=0o700)
        self.data = root / "data"
        self.socket = root / "socket"
        self.socket.mkdir(mode=0o700)

    def command(self, tool, args, **kwargs):
        return invoke(self.bin_dir, self.root, tool, args, **kwargs)

    def connection(self, user="postgres", db=DB):
        require(user in ("postgres", "a09_login"), "unexpected role")
        require(db in ("postgres", DB), "unexpected database")
        return ["--host=" + str(self.socket), "--port=" + PORT,
                "--username=" + user, "--dbname=" + db, "--no-password"]

    def sql(self, statement, user="postgres", db=DB, **kwargs):
        return self.command("psql", ["-X", "-qAt", "-v", "ON_ERROR_STOP=1",
                            "-v", "VERBOSITY=verbose", *self.connection(user, db),
                            "-f", "-"], sql=statement, **kwargs)

    def start(self):
        self.command("initdb", ["-D", self.data, "--username=postgres",
                     "--no-locale", "--encoding=UTF8", "--auth=trust"])
        # No TCP listener; only the newly created mode-0700 socket directory.
        with (self.data / "postgresql.conf").open("a", encoding="utf-8") as f:
            f.write("\nlisten_addresses = ''\nport = " + PORT +
                    "\nunix_socket_directories = '" + str(self.socket) +
                    "'\nunix_socket_permissions = 0700\n"
                    "password_encryption = 'scram-sha-256'\n")
        (self.data / "pg_hba.conf").write_text(
            "local all postgres trust\n"
            "local all a09_login scram-sha-256\n"
            "local all all reject\n", encoding="utf-8")
        self.command("pg_ctl", ["-D", self.data, "-l", self.root / "server.log",
                                "-w", "-t", "30", "start"])
        self.sql("CREATE DATABASE " + DB, db="postgres")
        require(self.sql("SHOW listen_addresses") == "", "TCP listener enabled")
        require(self.sql("SHOW unix_socket_directories") == str(self.socket),
                "unexpected socket directory")

    def stop(self):
        if (self.data / "postmaster.pid").exists():
            self.command("pg_ctl", ["-D", self.data, "-w", "-t", "30",
                                    "-m", "immediate", "stop"])
        require(not (self.data / "postmaster.pid").exists(), "cluster still running")


@contextmanager
def cluster(root, bin_dir):
    instance = Cluster(root, bin_dir)
    try:
        instance.start()
        yield instance
    finally:
        instance.stop()


def create_roles(c, password, reverse=False):
    require(re.fullmatch(r"[0-9a-f]{64}", password) is not None,
            "invalid synthetic password")
    names = ["a09_owner", "a09_reader", "a09_reviewer", "a09_login"]
    if reverse:
        names.reverse()
    for name in names:
        login = "LOGIN" if name == "a09_login" else "NOLOGIN"
        c.sql("CREATE ROLE " + name + " " + login +
              " NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS INHERIT")
    # A freshly generated password is injected via stdin, never CLI arguments.
    c.sql("ALTER ROLE a09_login PASSWORD '" + password + "';"
          "GRANT a09_reader TO a09_login;")


def seed(c):
    c.sql("""
CREATE SCHEMA a09 AUTHORIZATION a09_owner;
SET ROLE a09_owner;
CREATE TABLE a09.wallet (id integer PRIMARY KEY, balance_cents bigint NOT NULL,
                         private_note text NOT NULL);
INSERT INTO a09.wallet VALUES (1, 9007199254740993, 'synthetic only');
ALTER TABLE a09.wallet ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_fixture ON a09.wallet FOR SELECT TO a09_reader USING (id = 1);
GRANT USAGE ON SCHEMA a09 TO a09_reader, a09_reviewer;
GRANT SELECT (id, balance_cents) ON a09.wallet TO a09_reader, a09_reviewer;
ALTER DEFAULT PRIVILEGES IN SCHEMA a09 GRANT USAGE ON SEQUENCES TO a09_reader;
RESET ROLE;
""")


# Sort ACL entries by stable role/grantor names, not cluster-local OIDs.
FINGERPRINT_SQL = """
WITH entries AS (
 SELECT 'role' AS kind, rolname AS object_name,
 jsonb_build_array(rolsuper,rolinherit,rolcreaterole,rolcreatedb,
                   rolcanlogin,rolreplication,rolbypassrls) AS value
 FROM pg_roles WHERE rolname IN ('a09_owner','a09_reader','a09_reviewer','a09_login')
 UNION ALL
 SELECT 'membership', pg_get_userbyid(roleid)||':'||pg_get_userbyid(member),
 jsonb_build_array(pg_get_userbyid(grantor),admin_option,inherit_option,set_option)
 FROM pg_auth_members WHERE pg_get_userbyid(member) LIKE 'a09_%'
 UNION ALL
 SELECT 'schema', nspname, jsonb_build_array(pg_get_userbyid(nspowner))
 FROM pg_namespace WHERE nspname='a09'
 UNION ALL
 SELECT 'table', c.relname, jsonb_build_array(pg_get_userbyid(c.relowner),
 c.relrowsecurity,c.relforcerowsecurity)
 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname='a09' AND c.relkind='r'
 UNION ALL
 SELECT 'schema_acl', nspname, jsonb_build_array(
 CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
 pg_get_userbyid(x.grantor),x.privilege_type,x.is_grantable)
 FROM pg_namespace n CROSS JOIN LATERAL aclexplode(n.nspacl) x
 WHERE n.nspname='a09'
 UNION ALL
 SELECT 'table_acl', c.relname, jsonb_build_array(
 CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
 pg_get_userbyid(x.grantor),x.privilege_type,x.is_grantable)
 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 CROSS JOIN LATERAL aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) x
 WHERE n.nspname='a09' AND c.relkind='r'
 UNION ALL
 SELECT 'column_acl', c.relname||'.'||a.attname, jsonb_build_array(
 CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
 pg_get_userbyid(x.grantor),x.privilege_type,x.is_grantable)
 FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid
 JOIN pg_namespace n ON n.oid=c.relnamespace
 CROSS JOIN LATERAL aclexplode(a.attacl) x
 WHERE n.nspname='a09' AND a.attnum>0 AND NOT a.attisdropped
 UNION ALL
 SELECT 'default_acl', pg_get_userbyid(d.defaclrole)||':'||n.nspname||':'||d.defaclobjtype,
 jsonb_build_array(CASE WHEN x.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(x.grantee) END,
 pg_get_userbyid(x.grantor),x.privilege_type,x.is_grantable)
 FROM pg_default_acl d JOIN pg_namespace n ON n.oid=d.defaclnamespace
 CROSS JOIN LATERAL aclexplode(d.defaclacl) x WHERE n.nspname='a09'
 UNION ALL
 SELECT 'policy', tablename||':'||policyname, to_jsonb(p)
 FROM pg_policies p WHERE schemaname='a09'
)
SELECT coalesce(jsonb_agg(jsonb_build_array(kind,object_name,value)
 ORDER BY kind,object_name,value::text),'[]'::jsonb)::text FROM entries;
"""


def security_fingerprint(c):
    raw = json.loads(c.sql(FINGERPRINT_SQL))
    require(len(raw) > 10, "missing security metadata")
    return hashlib.sha256(json.dumps(raw, sort_keys=True,
                          separators=(",", ":")).encode()).hexdigest()


def business_fingerprint(c):
    rows = json.loads(c.sql("SELECT coalesce(jsonb_agg(to_jsonb(w) ORDER BY id),"
                           "'[]'::jsonb)::text FROM a09.wallet w"))
    require(len(rows) == 1, "unexpected synthetic row count")
    return hashlib.sha256(json.dumps(rows, sort_keys=True,
                          separators=(",", ":")).encode()).hexdigest()


def restricted_login(c, password):
    kwargs = {"user": "a09_login", "password": password}
    require(c.sql("SELECT current_user||':'||session_user", **kwargs) ==
            "a09_login:a09_login", "not an actual restricted login")
    require(c.sql("SELECT balance_cents FROM a09.wallet WHERE id=1", **kwargs) ==
            "9007199254740993", "restricted read failed")
    c.sql("SELECT private_note FROM a09.wallet", rejection="42501", **kwargs)
    c.sql("UPDATE a09.wallet SET balance_cents=0", rejection="42501", **kwargs)
    c.sql("SET ROLE a09_owner", rejection="42501", **kwargs)
    c.sql("SELECT 1", user="a09_login", password=secrets.token_hex(32),
          rejection="password authentication failed")


def ensure_empty(c):
    result = c.sql("""
SELECT CASE WHEN
 NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname NOT IN
 ('public','pg_catalog','information_schema','pg_toast')
 AND nspname NOT LIKE 'pg_temp_%' AND nspname NOT LIKE 'pg_toast_temp_%')
 AND NOT EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n
 ON n.oid=c.relnamespace WHERE n.nspname='public')
 AND NOT EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n
 ON n.oid=p.pronamespace WHERE n.nspname='public')
 THEN 'empty' ELSE 'occupied' END;
""")
    require(result == "empty", "restore target must be empty")


def restore(c, archive, expected):
    verify_archive(archive, expected)
    ensure_empty(c)
    # Preserve ownership and ACLs; role names were independently reconstructed.
    c.command("pg_restore", ["--single-transaction", "--exit-on-error",
              *c.connection(), archive])


def run(bin_dir):
    require(os.name == "posix" and os.geteuid() != 0,
            "run as an unprivileged local user")
    bin_dir = Path(bin_dir).resolve(strict=True)
    root = Path(tempfile.mkdtemp(prefix="a09-", dir="/tmp"))
    try:
        major = binary_major(bin_dir, root)
        password = secrets.token_hex(32)
        with cluster(root / "source", bin_dir) as src, cluster(root / "target", bin_dir) as dst:
            require(src.sql("SELECT system_identifier FROM pg_control_system()") !=
                    dst.sql("SELECT system_identifier FROM pg_control_system()"),
                    "source and target are not distinct clusters")
            create_roles(src, password)
            create_roles(dst, password, reverse=True)
            oid_sql = "SELECT oid FROM pg_roles WHERE rolname='a09_reader'"
            require(src.sql(oid_sql) != dst.sql(oid_sql), "role OID fixture not distinct")
            seed(src)
            restricted_login(src, password)
            expected_security = security_fingerprint(src)
            expected_business = business_fingerprint(src)
            archive = root / "fixture.dump"
            src.command("pg_dump", ["--format=custom", "--file=" + str(archive),
                                   *src.connection()])
            expected = digest(archive)
            tampered = root / "tampered.dump"
            shutil.copyfile(archive, tampered)
            with tampered.open("ab") as stream:
                stream.write(b"tamper")
            expect_rejection(lambda: restore(dst, tampered, expected),
                             "archive checksum mismatch")
            dst.sql("CREATE TABLE public.occupied (id integer)")
            expect_rejection(lambda: restore(dst, archive, expected),
                             "restore target must be empty")
            dst.sql("DROP TABLE public.occupied")
            restore(dst, archive, expected)
            require(security_fingerprint(dst) == expected_security, "security mismatch")
            require(business_fingerprint(dst) == expected_business, "business mismatch")
            restricted_login(dst, password)
            dst.sql("GRANT SELECT (private_note) ON a09.wallet TO a09_reader")
            require(security_fingerprint(dst) != expected_security, "extra grant undetected")
            dst.sql("REVOKE SELECT (private_note) ON a09.wallet FROM a09_reader")
            require(security_fingerprint(dst) == expected_security, "grant reversal mismatch")
            dst.sql("REVOKE SELECT (balance_cents) ON a09.wallet FROM a09_reader")
            require(security_fingerprint(dst) != expected_security, "missing grant undetected")
            dst.sql("GRANT SELECT (balance_cents) ON a09.wallet TO a09_reader")
            require(security_fingerprint(dst) == expected_security, "grant recovery mismatch")
            dst.sql("UPDATE a09.wallet SET balance_cents=9007199254740992")
            require(business_fingerprint(dst) != expected_business, "data change undetected")
            dst.sql("UPDATE a09.wallet SET balance_cents=9007199254740993")
            require(business_fingerprint(dst) == expected_business, "data recovery mismatch")
            restricted_login(dst, password)
        return {"postgres_major": major, "distinct_clusters": True,
                "distinct_role_oids": True, "security_equivalent": True,
                "business_equivalent": True, "actual_restricted_login": True,
                "wrong_password_rejected": True, "tamper_rejected": True,
                "occupied_target_rejected": True, "acl_mutations_detected": True,
                "business_mutation_detected": True, "clusters_stopped": True}
    finally:
        # Do not delete a running cluster's files if shutdown failed.
        require(not any(root.glob("*/data/postmaster.pid")), "cluster cleanup failed")
        shutil.rmtree(root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bin-dir", required=True, type=Path)
    args = parser.parse_args()
    try:
        print(json.dumps(run(args.bin_dir), sort_keys=True))
    except (RuntimeError, OSError, subprocess.TimeoutExpired) as exc:
        # OSError and TimeoutExpired can include command details.
        print("A09 restore failed: " + (str(exc) if isinstance(exc, RuntimeError)
                                       else type(exc).__name__))
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
