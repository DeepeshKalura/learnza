import 'dart:io';

/// Installs the tracked pre-commit hook (`.githooks/pre-commit`) for this
/// clone by pointing `core.hooksPath` at `.githooks`.
///
/// Run once per clone after pulling:
///   dart run tool/setup_git_hooks.dart
///
/// The hook itself is version-controlled; this script only wires it up.
/// It replaces the old behaviour of generating an untracked script into
/// `.git/hooks/` (bash written as `sh`, whole-tree `dart fix --apply`,
/// downgraded analyze, and a full `flutter test --coverage` per commit).
Future<void> main() async {
  final hookFile = File('.githooks/pre-commit');
  if (!hookFile.existsSync()) {
    stderr.writeln('❌ ${hookFile.path} not found. Run from the repo root.');
    exitCode = 1;
    return;
  }

  final chmod = await Process.run('chmod', ['+x', hookFile.path]);
  if (chmod.exitCode != 0) {
    stderr.writeln('❌ chmod +x failed: ${chmod.stderr}');
    exitCode = 1;
    return;
  }

  final config = await Process.run('git', [
    'config',
    'core.hooksPath',
    '.githooks',
  ]);
  if (config.exitCode != 0) {
    stderr.writeln('❌ git config core.hooksPath failed: ${config.stderr}');
    exitCode = 1;
    return;
  }

  stdout.writeln('✅ Pre-commit hook installed (core.hooksPath=.githooks).');
  stdout.writeln(
    'ℹ️ Old untracked .git/hooks/pre-commit (if any) is now bypassed.',
  );
}
