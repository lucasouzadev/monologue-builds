"""Only for a newly created, disposable simulator container. No real user content."""
import base64
import datetime as dt
import json
from pathlib import Path
import sys

root = Path(sys.argv[1]).resolve()
if root.name != "Documents" or "/Containers/Data/Application/" not in str(root):
    raise SystemExit("Refusing to seed anything outside a simulator Documents container.")
if any((root / name).exists() for name in ("compasso-entries", "compasso-remetente")):
    raise SystemExit("Refusing a simulator with existing diary or letter data.")

def write(relative, obj):
    p = root / relative
    p.parent.mkdir(parents=True, exist_ok=True)
    with p.open("x", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False)

now = dt.datetime.now(dt.timezone.utc)
for hours, suffix, body, flag in (
    (26, "qafavorite", "QA favorito sintético", "favorite"),
    (2, "qapin", "QA fixada sintética", "pinned"),
    (50, "qaordinary", "QA outra entrada sintética", None),
):
    at = now - dt.timedelta(hours=hours)
    key = f"{int(at.timestamp() * 1000)}-{suffix}"
    entry = {"id": key, "text": body, "createdAt": at.isoformat(timespec="milliseconds").replace("+00:00", "Z"), "tags": ["qa"]}
    if flag:
        entry[flag] = True
    write(f"compasso-entries/{key}/entry.json", entry)

# RFC 8032 public TEST VECTOR key, no private key, no actual contact or service.
address = base64.b32encode(bytes.fromhex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a")).decode().lower().rstrip("=")
sent_at = int(now.timestamp()) - 60
write("compasso-remetente/contacts.json", [{"address": address, "name": "Contato QA", "addedAt": int(now.timestamp() * 1000)}])
write("compasso-remetente/letters.json", [
    {"id": "qa-in-1", "entryId": "qa-in-1", "from": address, "text": "QA carta recebida um", "sentAt": sent_at - 20, "read": True},
    {"id": "qa-in-2", "entryId": "qa-in-2", "from": address, "text": "QA carta recebida dois", "sentAt": sent_at, "read": False},
])
write("compasso-remetente/sent.json", [
    {"id": "qa-out-1", "to": address, "text": "QA carta enviada um", "sentAt": sent_at - 10},
])
# Do not trigger the first-run system permissions prompt or register with any service.
write("compasso-remetente/push-asked.json", {"asked": True})
