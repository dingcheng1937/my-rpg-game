"""Rebuild numeric reference tables from the verified OpenDotA release.

This is an optional, offline operation. The game and normal checks do not
require an archive reader, local maps or a Warcraft installation.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import struct

DATA = Path(__file__).resolve().parents[2] / "data" / "dota"
KINDS = {"units": "w3u", "abilities": "w3a", "items": "w3t"}
# Only numeric changes and object ID links. No asset paths or script bodies.
LINKS = {"uhab", "uabi", "iabi", "useu", "usei", "abuf", "aefs", "utra", "uupt"}


def read_table(body, leveled):
    buf = io.BytesIO(body)

    def number():
        return struct.unpack("<i", buf.read(4))[0]

    def code():
        return buf.read(4).decode("latin-1").rstrip("\0")

    if number() != 2:
        raise ValueError("Expected object table version 2")
    records = {}
    for _ in range(2):  # modified stock objects, then custom objects
        for _ in range(number()):
            parent, custom = code(), code()
            fields = {"base": parent}
            for _ in range(number()):
                key, kind = code(), number()
                level = number() if leveled else 0
                if leveled:
                    number()  # metadata column, already identified by the field ID
                if kind == 0:
                    value = number()
                elif kind in (1, 2):
                    value = round(struct.unpack("<f", buf.read(4))[0], 6)
                elif kind == 3:
                    start = buf.tell()
                    end = body.index(b"\0", start)
                    buf.seek(end + 1)
                    value = body[start:end].decode("utf-8", "replace").split(",") if key in LINKS else None
                else:
                    raise ValueError(f"Unknown object value type {kind}")
                code()  # record terminator
                if value is None:
                    continue
                if leveled:
                    fields.setdefault(key, {})[level] = value
                else:
                    fields[key] = value
            records[custom or parent] = fields
    if buf.tell() != len(body):
        raise ValueError("Incomplete object table parse")
    return records


def serialize(records):
    # One object per line makes ID searches and source control diffs useful.
    lines = [f"  {json.dumps(key)}: {json.dumps(row, sort_keys=True, allow_nan=False)}"
             for key, row in sorted(records.items())]
    return "{\n" + ",\n".join(lines) + "\n}\n"


def extract(write):
    manifest = json.loads((DATA / "manifest.json").read_text("utf-8"))
    version = manifest["versions"]["6.83d"]
    snapshot = json.loads((DATA / version["snapshot"]).read_text("utf-8"))
    path = DATA / "sources" / "6.83d" / snapshot["release"]
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != snapshot["sha256"]:
        raise ValueError("Unexpected W3X checksum. No output written.")
    try:
        import mpyq
    except ImportError as exc:
        raise SystemExit("Optional dependency missing. Install mpyq to read W3X.") from exc
    archive = mpyq.MPQArchive(io.BytesIO(raw[512:] if raw[:4] == b"HM3W" else raw), listfile=False)
    tables = {}
    for name, ext in KINDS.items():
        rows = read_table(archive.read_file("war3map." + ext), ext == "w3a")
        if len(rows) != version["counts"][name]:
            raise ValueError(f"Unexpected {name} count {len(rows)}")
        destination = (DATA / version["tables"][name]).resolve()
        if destination.parent != (DATA / "reference" / "6.83d").resolve():
            raise ValueError(f"Unexpected target {destination}")
        print(f"{len(rows)} {name} -> {destination}")
        tables[destination] = serialize(rows)
    for dest, text in tables.items():
        if write:
            if not dest.exists() or dest.read_text("utf-8") != text:
                dest.write_text(text, encoding="utf-8", newline="\n")
        elif dest.read_text("utf-8") != text:
            raise ValueError(f"Reference differs from W3X: {dest.name}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    actions = parser.add_mutually_exclusive_group(required=True)
    actions.add_argument("--write", action="store_true", help="Refresh just the three numeric tables")
    actions.add_argument("--check", action="store_true", help="Compare W3X data to the checked-in tables")
    extract(parser.parse_args().write)
