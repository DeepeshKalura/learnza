"""Backfill `nameLower` on existing group documents.

Batch 13 dual-writes `nameLower` from every app writer, but groups
created before that have no such field and are invisible to the new
prefix search (the app falls back to fetch-all contains() filtering
until this runs). This one-off admin script fills the gap.

OWNER RUNBOOK (never auto-run by agents):
  1. Dry run (default):  python3 backend/backfill_group_name_lower.py
     Prints scanned / would-update / skipped counts. Writes nothing.
  2. Apply:              python3 backend/backfill_group_name_lower.py --apply
  3. Confirm `skipped=0` (or only docs with missing/blank name), then the
     app-side legacy fallback in searchGroupsByName can be removed in a
     follow-up batch.

Follows backend/update_firestore_users.py precedent: local
serviceAccountKey.json next to the scripts, batched writes (100/commit).
Only writes where nameLower is missing or mismatched; `name` is never
modified. Old clients ignore the unknown key.
"""

import argparse
import os

import firebase_admin
from firebase_admin import credentials, firestore


def get_db():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    key_path = os.path.join(script_dir, "serviceAccountKey.json")
    if not firebase_admin._apps:
        cred = credentials.Certificate(key_path)
        firebase_admin.initialize_app(cred)
    return firestore.client()


def compute_name_lower(name) -> str:
    return (name or "").strip().lower()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--apply",
        action="store_true",
        help="write changes (default is dry-run: print counts only)",
    )
    args = parser.parse_args()

    db = get_db()
    scanned = 0
    would_update = 0
    skipped = 0

    batch = db.batch()
    pending = 0

    for doc in db.collection("groups").stream():
        scanned += 1
        data = doc.to_dict() or {}
        expected = compute_name_lower(data.get("name"))
        if not expected or data.get("nameLower") == expected:
            skipped += 1
            continue
        would_update += 1
        if args.apply:
            batch.update(doc.reference, {"nameLower": expected})
            pending += 1
            if pending >= 100:
                batch.commit()
                batch = db.batch()
                pending = 0

    if args.apply and pending:
        batch.commit()

    mode = "APPLIED" if args.apply else "DRY RUN (no writes)"
    print(f"[{mode}] scanned={scanned} updated={would_update} skipped={skipped}")


if __name__ == "__main__":
    main()
