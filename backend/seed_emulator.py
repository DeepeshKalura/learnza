"""Seed synthetic demo data into the local Firebase emulator suite.

Batch 21 (#87 follow-up): the app can now point at emulators
(`--dart-define=APP_ENV=development`, batches 16-18), but the suite
starts empty. This script creates a tiny, clearly-synthetic dataset:
1 admin + 1 teacher + 1 student, 1 course, 2 books, 1 group.

OWNER RUNBOOK (never auto-run by agents):
  1. Start emulators:  firebase emulators:start --only auth,firestore,storage
  2. Export emulator hosts (Admin SDK picks these up automatically):
       export FIRESTORE_EMULATOR_HOST=localhost:8080
       export FIREBASE_AUTH_EMULATOR_HOST=localhost:9099
  3. Dry run (default):  python3 backend/seed_emulator.py
     Prints the plan. Writes nothing.
  4. Apply:              python3 backend/seed_emulator.py --apply

SAFETY: refuses to run unless FIRESTORE_EMULATOR_HOST is set AND the
project id is `demo-*` (default demo-learnza). It never loads
serviceAccountKey.json and never calls credentials.Certificate, so
connecting to a real project requires deliberately forging both
guards. All accounts are synthetic (@demo.learnza) with the password
below, emulator-only. Idempotent: fixed doc ids + merge sets, and
existing auth users are reused. Re-running is safe.

No storage blobs are seeded (bookUrl/thumbnail stay null).
"""

import argparse
import os
import sys
from datetime import datetime, timezone

# NOTE: firebase_admin imports are deferred into main()/ensure_user()
# (after the emulator guard) so `--help` and the refuse-to-run path work
# in environments without firebase-admin installed, and so the guard
# fails closed before any SDK import side effects.

PROJECT_ID = "demo-learnza"
DEMO_PASSWORD = "demo-password-123"  # synthetic, emulator-only

USERS = [
    ("admin@demo.learnza", "Demo Admin", "admin"),
    ("teacher@demo.learnza", "Demo Teacher", "teacher"),
    ("student@demo.learnza", "Demo Student", "student"),
]


def guard_or_exit() -> str:
    emulator_host = os.environ.get("FIRESTORE_EMULATOR_HOST", "")
    project = (
        os.environ.get("FIREBASE_PROJECT_ID")
        or os.environ.get("GCLOUD_PROJECT")
        or PROJECT_ID
    )
    if not emulator_host or not project.startswith("demo-"):
        print(
            "Refusing to run: requires FIRESTORE_EMULATOR_HOST set and a "
            f"demo-* project (got host={emulator_host!r}, project={project!r}). "
            "Start the suite with `firebase emulators:start` first.",
            file=sys.stderr,
        )
        raise SystemExit(2)
    return project


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def ensure_user(email: str, full_name: str, role: str, apply: bool) -> str:
    """Create (or reuse) the auth user; return uid (placeholder if dry)."""
    if not apply:
        return f"demo-uid-for-{email}"
    from firebase_admin import auth
    try:
        record = auth.create_user(
            email=email, password=DEMO_PASSWORD, display_name=full_name
        )
        return record.uid
    except auth.EmailAlreadyExistsError:
        return auth.get_user_by_email(email).uid


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--apply",
        action="store_true",
        help="write seed data (default is dry-run: print the plan only)",
    )
    args = parser.parse_args()

    project = guard_or_exit()

    import firebase_admin
    from firebase_admin import firestore

    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from update_firestore_users import generate_search_keywords

    if not firebase_admin._apps:
        firebase_admin.initialize_app(options={"projectId": project})
    db = firestore.client()

    mode = "APPLY" if args.apply else "DRY RUN (no writes)"
    print(f"[{mode}] project={project} host={os.environ['FIRESTORE_EMULATOR_HOST']}")

    uids = {}
    for email, full_name, role in USERS:
        uid = ensure_user(email, full_name, role, args.apply)
        uids[role] = uid
        print(f"  user {role}: {email} -> {uid}")
        if args.apply:
            db.collection("users").document(uid).set(
                {
                    "uid": uid,
                    "email": email,
                    "fullName": full_name,
                    "role": role,
                    "title": None,
                    "address": None,
                    "phoneNumber": None,
                    "profileImageURL": None,
                    "batch": "demo-batch",
                    "motherName": None,
                    "fatherName": None,
                    "lastSeen": None,
                    "isActive": True,
                    "isOnline": False,
                    "blockedUsers": [],
                    "contactUsers": [],
                    "fcmTokens": [],
                    "courseId": None,
                    "departmentId": None,
                    "searchableKeywords": generate_search_keywords(full_name),
                    "banReason": None,
                    "bannedById": None,
                    "createdAt": now_iso(),
                },
                merge=True,
            )

    print("  course: Demo Course (demo-course-1)")
    if args.apply:
        db.collection("courses").document("demo-course-1").set(
            {
                "id": "demo-course-1",
                "name": "Demo Course",
                "year": 1,
                "description": "Synthetic course seeded for local emulator testing.",
                "shortName": "DEMO",
                "courseImageUrl": None,
                "departmentId": None,
                "isActive": True,
                "createdAt": now_iso(),
                "updatedAt": now_iso(),
            },
            merge=True,
        )

    for index in (1, 2):
        book_id = f"demo-book-{index}"
        print(f"  book: Demo Book {index} ({book_id})")
        if args.apply:
            db.collection("books").document(book_id).set(
                {
                    "id": book_id,
                    "bookTitle": f"Demo Book {index}",
                    "description": "Synthetic book seeded for local emulator testing.",
                    "language": "en",
                    "author": ["Demo Author"],
                    "categories": [],
                    "isActive": True,
                    "founded": True,
                    "courseId": "demo-course-1",
                    "year": 1,
                    "createdAt": now_iso(),
                    "updatedAt": now_iso(),
                },
                merge=True,
            )

    print("  group: Demo Group (demo-group-1)")
    if args.apply:
        # Wire shape mirrors model/groups_provider.createGroups exactly,
        # incl. batch-13/19 dual-writes (nameLower, memberIds).
        db.collection("groups").document("demo-group-1").set(
            {
                "id": "demo-group-1",
                "name": "Demo Group",
                "nameLower": "demo group",
                "description": "Synthetic group seeded for local emulator testing.",
                "imageUrl": None,
                "coverImageUrl": None,
                "members": [
                    {"id": uids["student"], "role": "admin"},
                    {"id": uids["teacher"], "role": "member"},
                ],
                "memberIds": [uids["student"], uids["teacher"]],
                "createdAt": now_iso(),
                "updatedAt": now_iso(),
                "privacy": "private",
                "pendingInvites": [],
            },
            merge=True,
        )

    print(f"[{mode}] done. Logins (emulator only): {', '.join(e for e, _, _ in USERS)} / {DEMO_PASSWORD}")


if __name__ == "__main__":
    main()
