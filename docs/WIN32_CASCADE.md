# win32-6 / file_picker-13 cascade — deferred (batch 20 record)

Status: **deferred pending owner decision** (no code change). Current
state is safe and AGP9-ready where it matters: `file_picker ^11.0.3`
(batch 19) already supports AGP 9 on Android. The 12.x/13.x federation
line cannot resolve in this repo today because it requires
`win32 ^6.3.0` while several plugins pin `win32 ^5.x`. This document
records the proven blocker chain and the copy-paste recipes so the
future batch is execution + device verification, not new investigation.

## Proven blocker chain (solver experiments, batch 20)

- **E1** `file_picker ^13.0.0` alone → fails: `windows_file_picker`
  (1.x/2.x) requires `win32 ^6.3.0`; `share_plus <13.0.0` needs
  `win32 ^5.5.3`.
- **E2** + `share_plus ^13` (win32 ^6.0.1 ✓) + `package_info_plus ^10`
  (win32 ^6.0.1 ✓) → fails: `feedback_github <1.2.4` needs
  `package_info_plus ^8`, `feedback_github >=1.2.2` needs
  `firebase_storage ^13.0.1`; app pins storage ^12. Only
  `feedback_github 1.2.4` allows `device_info_plus ^13.1.0` (win32 ^6) +
  `package_info_plus ^10.1.0` — and pins `firebase_storage ^13.0.1` +
  `firebase_core ^4.1.0`.
- **E3** + `feedback_github ^1.2.4` + storage ^13 + core ^4 → fails:
  `firebase_messaging ^15.2.7` (and core-3 auth/firestore/database/
  functions lines) require `firebase_core ^3.14.0`.
- **Dead ends verified:** `share_plus 12.x` still win32 ^5.5.3;
  `device_info_plus 12.x` still ^5.11.0; `package_info_plus 9.x` still
  ^5.5.3; `feedback_github 1.2.2/1.2.3` are a trap (storage ^13/core ^4
  but device_info still ^11/win32 ^5).

## Recipe A — dedicated Firebase-major batch (resolves, device-gated)

Bump: `file_picker ^13.0.0`, `share_plus ^13.0.0`,
`package_info_plus ^10.1.0`, `feedback_github ^1.2.4`,
`firebase_core ^4.1.0`, `firebase_storage ^13.0.1`,
`firebase_auth ^6.0.0`, `cloud_firestore ^6.0.0`,
`firebase_database ^12.0.0`, `firebase_messaging ^16.0.0`,
`cloud_functions ^6.0.0` → resolves (53 lock entries changed, win32
5.14.0 → 6.4.0, +7 federation packages; resolved e.g. file_picker
13.6.1, feedback_github 1.2.4, core 4.15.2, storage 13.6.1, auth 6.7.1,
firestore 6.10.2, database 12.6.1, messaging 16.7.1, functions 6.5.1,
device_info_plus 13.3.0, package_info_plus 10.2.2, share_plus 13.3.1).
`quill_native_bridge_windows` auto-resolves to 0.1.1 (win32 ^6.2.0)
within existing `flutter_quill ^11.4.1` — no quill bump needed.

Callsite adaptations (scratch-proven: exactly 6 analyze issues → 0):
1. `input_message_widget.dart`: `FilePickerResult? r = await
   FilePicker.pickFiles()` →
   `final pickedFile = await FilePicker.pickFile(); if
   (pickedFile?.path != null && mounted) { _navigateToPreview(context,
   File(pickedFile!.path!)); }` (13.x `pickFiles()` returns
   `Future<List<PlatformFile>>`; `pickFile()` preserves single-pick).
2. `lib/main.dart`: add `hide FirebaseService` to the
   `package:firebase_core/firebase_core.dart` import (core 4 exports
   its own `FirebaseService`, colliding with ours at 5 use sites).

Verified no-adaptation-needed: share_plus 13 (`SharePlus.instance
.share(ShareParams(...))` unchanged), feedback_github 1.2.4 (both
`showAndUploadToGitHub` callsites compile unchanged, incl. its
`onSucces` spelling), package_info_plus 10
(`PackageInfo.fromPlatform()` unchanged), all Firebase
auth/firestore/storage/database/messaging/functions callsites compile
under the new majors. Scratch gates passed (analyze zero, debug APK
built on AGP 8.11.1).

**Why not now:** zero Android/AGP9 gain (11.0.3 already AGP9-ready);
price is 7 Firebase majors landing without device verification
(auth/messaging/storage behavior is exactly what compile gates can't
prove); `feedback_github 1.2.4` caps Firebase at core ^4/storage ^13
while latest is core 5/storage 14 — Recipe A buys immediate
obsolescence and a second forced jump. **Gate before A:** device pass
(sign-in, FCM receive, storage upload, feedback-to-GitHub).

## Recipe C — drop feedback_github (smallest honest path)

Remove `feedback_github` (callsites: `drawer_widget.dart`,
`student_union_about_screen.dart`; token plumbing in `app_config.dart`)
+ `file_picker ^13` + `share_plus ^13` + `package_info_plus ^10` →
resolves (32 lock entries; drops feedback_github/github/device_info
chain), Firebase untouched. Removes a shipped feature (batch-13 #106
wiring) — product decision, and frees a future direct jump to the
core-5 Firebase line.

## Rejected: dependency_overrides win32 ^6.3.0

Resolves with file_picker 13 alone (analyze clean after pickFile fix)
but silently breaks the Windows desktop target (share_plus 11 /
device_info 11 / package_info 8 / quill 0.0.1 Windows code compiled
against win32-5 APIs). Linux-host gates cannot catch it. Do not use.

## Revival trigger

Revisit when any of: (a) `feedback_github` supports the core-5
Firebase line, (b) owner approves device-verified Recipe A, or
(c) owner approves dropping feedback_github (Recipe C). Until then
`file_picker ^11.0.3` stays (AGP9-ready Android; only the 12/13
federation is deferred).
