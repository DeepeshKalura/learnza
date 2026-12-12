"""Backfill `memberIds` on existing group documents.

Batch 19 dual-writes `memberIds` (denormalized member uid list) from
every app writer, but groups created before that have no such field.
A future member-scoped rules change (`request.auth.uid in
resource.data.memberIds`) needs this field on every group first —
Firestore rules have no way to project membership out of the
`members` list-of-maps shape stored today.

OWNER RUNBOOK (never auto-run by agents):
  1. Dry run (default):  python3 backend/backfill_group_member_ids.py
     Prints scanned / would-update / skipped counts. Writes nothing.
  2. Apply:              python3 backend/backfill_group_member_ids.py --apply
  3. Confirm skipped docs are only malformed `members` (missing/not a
     list/entries without id) and would-update == 0 on a second dry run.
  4. ONLY THEN is a rules change referencing memberIds safe to deploy
     (separate owner-gated step; do not deploy rules before this).

Follows backend/backfill_group_name_lower.py precedent: local
serviceAccountKey.json next to the scripts, batched writes (100/commit).
Only writes where memberIds is missing or mismatched; `members` and
all other fields are never modified. Old clients ignore the unknown key.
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


def compute_member_ids(members):
    """Derive the uid list from a stored `members` value.

    Returns None (caller skips the doc) if `members` is missing/not a
    list, or any entry is not a dict or has a missing/blank `id`.
    An empty members list is valid and returns [].
    """
    if not isinstance(members, list):
        return None
    ids = []
    for entry in members:
        if not isinstance(entry, dict):
            return None
        member_id = entry.get("id")
        if not isinstance(member_id, str) or not member_id.strip():
            return None
        ids.append(member_id)
    return ids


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
        expected = compute_member_ids(data.get("members"))
        if expected is None or data.get("memberIds") == expected:
            skipped += 1
            continue
        would_update += 1
        if args.apply:
            batch.update(doc.reference, {"memberIds": expected})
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
