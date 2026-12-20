import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as path;

import '../../util/util.dart';

/// Header the native messaging host uses to authenticate to the desktop RPC.
const hostRpcTokenHeader = 'x-tidespeed-host-token';

const _hostTokenFileName = 'tidespeed_host.token';

/// A fresh 256-bit token, hex encoded. Generated per app launch so a token
/// captured from a previous run (or a stale token file) is worthless.
String generateRpcToken() {
  final random = Random.secure();
  return List.generate(32, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Where the native host (cmd/host) looks for the current host RPC token.
///
/// Windows: the pipe has no filesystem location and the install directory may
/// be shared between users, so the token lives under the per-user
/// %LOCALAPPDATA%. Other platforms: next to the unix socket, which is also
/// where the host executable is installed, so the host finds it beside
/// itself. Keep this in sync with hostTokenPath in cmd/host/token.go.
Future<String> hostRpcTokenPath() async {
  if (Util.isWindows()) {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    if (localAppData != null && localAppData.isNotEmpty) {
      return path.join(localAppData, 'Tidespeed', _hostTokenFileName);
    }
  }
  return Util.homePathJoin(_hostTokenFileName);
}

/// Publishes the host RPC [token] where the native host reads it.
Future<void> publishHostRpcToken(String token) async {
  await publishRpcTokenFile(await hostRpcTokenPath(), token);
}

/// Publishes [token] at [targetPath], readable only by the current user.
///
/// The token is staged in a sibling temp file, locked down, then renamed over
/// the target so a reader never observes a partial or broadly readable file.
Future<void> publishRpcTokenFile(String targetPath, String token) async {
  final directory = Directory(path.dirname(targetPath));
  await directory.create(recursive: true);
  final staged = File(path.join(directory.path, '.${path.basename(targetPath)}.$pid.tmp'));
  try {
    await staged.writeAsString('$token\n', flush: true);
    await _restrictToCurrentUser(staged.path);
    await staged.rename(targetPath);
  } catch (_) {
    try {
      await staged.delete();
    } catch (_) {}
    rethrow;
  }
}

/// Removes the published host token on shutdown.
Future<void> removeHostRpcToken(String token) async {
  await removeRpcTokenFile(await hostRpcTokenPath(), token);
}

/// Removes the token file at [targetPath], but only if it still holds
/// [token]: a newer instance may already have published its own.
Future<void> removeRpcTokenFile(String targetPath, String token) async {
  try {
    final file = File(targetPath);
    if (await file.exists() && (await file.readAsString()).trim() == token) {
      await file.delete();
    }
  } catch (_) {}
}

Future<void> _restrictToCurrentUser(String filePath) async {
  if (Util.isWindows()) {
    await _restrictWindowsAcl(filePath);
    return;
  }
  // Best effort: the socket directory is already per-user, but the token
  // file itself must not be group/world readable under a lax umask.
  try {
    await Process.run('chmod', ['600', filePath]);
  } catch (_) {}
}

/// Best-effort Windows equivalent of chmod 600: drop inherited ACL entries
/// (the %LOCALAPPDATA% profile ACL already excludes other standard users)
/// and grant only the current user, SYSTEM and Administrators. Any failure
/// leaves the inherited profile ACL in place rather than risking a file the
/// host cannot read.
Future<void> _restrictWindowsAcl(String filePath) async {
  try {
    final whoami = await Process.run('whoami', ['/user']);
    if (whoami.exitCode != 0) return;
    final sid = RegExp(r'S-1-\d+(?:-\d+)+').firstMatch(whoami.stdout.toString())?.group(0);
    if (sid == null) return;
    await Process.run('icacls', [
      filePath,
      '/inheritance:r',
      '/grant:r',
      '*$sid:F',
      '*S-1-5-18:F', // SYSTEM
      '*S-1-5-32-544:F', // Administrators
    ]);
  } catch (_) {}
}
