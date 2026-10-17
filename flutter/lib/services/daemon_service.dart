import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'database_service.dart';

class DaemonService {
  DaemonService._();

  /// Checks if the daemon HTTP/socket server on 127.0.0.1:1947 is active.
  static Future<bool> isDaemonRunning() async {
    try {
      final socket = await Socket.connect(
        '127.0.0.1',
        1947,
        timeout: const Duration(milliseconds: 500),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Finds the path to the daemon executable (`bin/Clipboard.exe`).
  ///
  /// Protects against accidentally pointing to the Flutter runner executable
  /// which is also named `Clipboard.exe` on Windows release builds.
  static String? findDaemonExecutable() {
    final dbPath = DatabaseService.instance.currentDbPath;
    if (dbPath != null) {
      final candidate = p.join(File(dbPath).parent.path, 'Clipboard.exe');
      if (File(candidate).existsSync() && !_isCurrentExecutable(candidate)) {
        return p.canonicalize(candidate);
      }
    }

    final current = Directory.current.path;
    final exeDir = File(Platform.resolvedExecutable).parent.path;

    // 1. Walk up from executable directory, skipping intermediate build/runner folders
    Directory? dir = Directory(exeDir);
    while (dir != null) {
      final dirLower = dir.path.toLowerCase();
      final isInsideBuild =
          dirLower.contains('build') || dirLower.contains('runner');
      if (!isInsideBuild) {
        final binExe = File(p.join(dir.path, 'bin', 'Clipboard.exe'));
        if (binExe.existsSync() && !_isCurrentExecutable(binExe.path)) {
          return p.canonicalize(binExe.path);
        }
        final directExe = File(p.join(dir.path, 'Clipboard.exe'));
        if (directExe.existsSync() &&
            !_isCurrentExecutable(directExe.path) &&
            p.basename(dir.path) == 'bin') {
          return p.canonicalize(directExe.path);
        }
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }

    // 2. Walk up from current working directory
    dir = Directory(current);
    while (dir != null) {
      final dirLower = dir.path.toLowerCase();
      final isInsideBuild =
          dirLower.contains('build') || dirLower.contains('runner');
      if (!isInsideBuild) {
        final binExe = File(p.join(dir.path, 'bin', 'Clipboard.exe'));
        if (binExe.existsSync() && !_isCurrentExecutable(binExe.path)) {
          return p.canonicalize(binExe.path);
        }
        final directExe = File(p.join(dir.path, 'Clipboard.exe'));
        if (directExe.existsSync() &&
            !_isCurrentExecutable(directExe.path) &&
            p.basename(dir.path) == 'bin') {
          return p.canonicalize(directExe.path);
        }
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }

    // 3. Direct candidate fallbacks
    final candidates = [
      p.join(current, 'bin', 'Clipboard.exe'),
      p.join(current, '..', 'bin', 'Clipboard.exe'),
      p.join(exeDir, 'bin', 'Clipboard.exe'),
      p.join(exeDir, '..', 'bin', 'Clipboard.exe'),
      p.join(exeDir, 'Clipboard.exe'),
    ];

    for (final c in candidates) {
      final file = File(c);
      if (file.existsSync() && !_isCurrentExecutable(file.path)) {
        return p.canonicalize(file.path);
      }
    }

    return null;
  }

  static bool _isCurrentExecutable(String path) {
    try {
      final canonicalTarget = p.canonicalize(path);
      final canonicalCurrent = p.canonicalize(Platform.resolvedExecutable);
      return canonicalTarget.toLowerCase() == canonicalCurrent.toLowerCase();
    } catch (_) {
      return false;
    }
  }

  /// Starts the daemon in detached mode and waits until it is reachable on port 1947.
  static Future<bool> startDaemon() async {
    if (await isDaemonRunning()) return true;

    final exePath = findDaemonExecutable();
    if (exePath == null) {
      debugPrint('Daemon executable (Clipboard.exe) could not be found.');
      return false;
    }

    final workingDir = File(exePath).parent.path;
    try {
      await Process.start(
        exePath,
        [],
        mode: ProcessStartMode.detached,
        workingDirectory: workingDir,
      );
    } catch (e) {
      debugPrint('Failed to spawn daemon process: $e');
      return false;
    }

    // Poll for up to 3 seconds for port 1947 to respond
    for (int i = 0; i < 6; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (await isDaemonRunning()) {
        return true;
      }
    }

    return false;
  }
}
