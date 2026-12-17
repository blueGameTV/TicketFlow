#!/usr/bin/env python3
"""TicketFlow V1.4.0: export SOURCE CODE ONLY for review before GitHub sync.

This does not upload data anywhere. The generated archive MUST be inspected
manually for secrets before sharing or committing.
"""
from __future__ import annotations

import argparse
import hashlib
import pathlib
import re
import sys
import zipfile

SAFE_EXT = {".php", ".css", ".js", ".sql", ".sh", ".py", ".md", ".txt",
            ".json", ".yml", ".yaml", ".xml", ".htaccess", ".svg", ".ini"}
SAFE_NAMES = {"VERSION", ".gitignore", ".editorconfig", "LICENSE", "NOTICE"}
DENY_PARTS = {".git", ".env", ".venv", "storage", "backups", "backup", "uploads",
              "sessions", "cache", "logs", "__pycache__", "node_modules",
              ".idea", ".vscode", "private", "secrets", "tmp"}
DENY_FILES = {"config.php", "mfa.key", ".env", "credentials.json", "id_rsa",
              "known_hosts", "authorized_keys", "issue.net", "issue"}
DENY_SUFFIX = {".key", ".pem", ".p12", ".pfx", ".sqlite", ".db", ".bak", ".dump", ".log", ".zip", ".tar", ".gz"}
MAX_FILE = 3 * 1024 * 1024
SUSPICIOUS = re.compile(
    r"(?i)(-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|"
    r"(?:(?:api[_-]?key|secret[_-]?key|password|db[_-]?pass)\s*[:=]\s*['\"][^'\"]{6,})"
)
def allowed(rel: pathlib.Path) -> bool:
    parts = {p.lower() for p in rel.parts}
    if parts & DENY_PARTS or rel.name.lower() in DENY_FILES:
        return False
    if rel.suffix.lower() in DENY_SUFFIX:
        return False
    return rel.suffix.lower() in SAFE_EXT or rel.name in SAFE_NAMES

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--app", type=pathlib.Path, default=pathlib.Path("/var/www/ticketflow"))
    ap.add_argument("--output", type=pathlib.Path, default=pathlib.Path("/root/ticketflow-v140-source-only.zip"))
    ns = ap.parse_args()
    base = ns.app.resolve(strict=True)
    output = ns.output.resolve()
    if not base.is_dir():
        ap.error("Application directory does not exist")
    exported: list[str] = []
    issues: list[str] = []
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as z:
        for path in sorted(base.rglob("*")):
            if not path.is_file() or path.is_symlink():
                continue
            rel = path.relative_to(base)
            if not allowed(rel) or path.stat().st_size > MAX_FILE:
                continue
            data = path.read_bytes()
            # Do not export suspicious text; require human review instead.
            if SUSPICIOUS.search(data.decode("utf-8", "replace")):
                issues.append(str(rel))
                continue
            z.writestr(str(rel), data)
            exported.append(str(rel))
        z.writestr("_EXPORT-MANIFEST.txt", 
            "TicketFlow v1.4.0 - source-only export, NOT verified as secret-free.\n"
            "Source directory: [redacted]\n"
            "Files: " + str(len(exported)) + "\n"
            "Exported SHA256:\n" +
            "\n".join(f"{hashlib.sha256((base / p).read_bytes()).hexdigest()}  {p}" for p in exported) +
            "\nExcluded for manual review:\n" + "\n".join(issues) + "\n")
    print(f"Archive created: {output} ({len(exported)} source files)")
    if issues:
        print("Excluded files containing possible credentials:", ", ".join(issues), file=sys.stderr)
    print("IMPORTANT: manually inspect the ZIP for secrets before uploading.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
