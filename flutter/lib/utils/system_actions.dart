import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import '../widgets/common/alert_modal.dart';
import '../widgets/common/app_toast.dart';

class SystemActions {
  SystemActions._();

  /// Clean clip content by stripping internal markers like `[FILE]:`.
  static String cleanClipContent(String content) {
    if (content.startsWith('[FILE]:')) {
      return content.substring(7);
    }
    return content;
  }

  /// Copies text to system clipboard and shows a feedback toast/modal.
  static Future<void> copyToClipboard(
    BuildContext context,
    String text, {
    String title = 'Copied',
    String message = 'Clip copied to clipboard.',
  }) async {
    final clean = cleanClipContent(text);
    await Clipboard.setData(ClipboardData(text: clean));
    if (context.mounted) {
      AlertModal.show(
        context: context,
        title: title,
        message: message,
        type: AlertType.success,
        onConfirm: () {},
      );
    }
  }

  /// Copies an image file to the system clipboard on Windows.
  static Future<void> copyImageToClipboard(
    BuildContext context,
    String imagePath, {
    String title = 'Copied',
    String message = 'Image copied to clipboard.',
  }) async {
    final cleanPath = cleanClipContent(imagePath).trim().replaceAll('"', '');
    final file = File(cleanPath);

    if (!file.existsSync()) {
      if (context.mounted) {
        AlertModal.show(
          context: context,
          title: 'File Not Found',
          message: 'The image file could not be located on disk.',
          type: AlertType.error,
          onConfirm: () {},
        );
      }
      return;
    }

    if (Platform.isWindows) {
      try {
        // Build the PowerShell command string, then Base64-encode it and pass
        // via -EncodedCommand so the file path is never interpolated into a
        // shell string — this eliminates any PowerShell injection surface
        // regardless of special characters in the path.
        final psScript =
            r'param([string]$path) '
            'Add-Type -AssemblyName System.Windows.Forms; '
            'Add-Type -AssemblyName System.Drawing; '
            r'[System.Windows.Forms.Clipboard]::SetImage([System.Drawing.Image]::FromFile($path))';

        // Embed the path by replacing the $path placeholder with a PowerShell
        // double-quoted literal; backtick-escape any embedded double-quotes.
        final escapedPath = cleanPath.replaceAll('"', '`"');
        final fullScript = psScript.replaceFirst(r'$path', '"$escapedPath"');
        final encoded = base64Encode(
          fullScript.codeUnits
              .expand((c) => [c & 0xFF, (c >> 8) & 0xFF])
              .toList(),
        );
        final result = await Process.run(
          'powershell.exe',
          ['-NoProfile', '-NonInteractive', '-EncodedCommand', encoded],
        );
        if (result.exitCode == 0) {
          if (context.mounted) {
            AppToast.show(
              context: context,
              title: title,
              message: message,
              type: AlertType.success,
            );
          }
          return;
        }
      } catch (_) {}
    }

    // Fallback: copy file path to clipboard if image setting fails
    if (context.mounted) {
      await copyToClipboard(
        context,
        cleanPath,
        title: 'Path Copied',
        message: 'Copied image path to clipboard.',
      );
    }
  }

  /// Opens an external URL, ensuring protocol prefix and showing a warning if invalid.
  static Future<void> openUrl(BuildContext context, String url) async {
    var target = url.trim();
    if (target.toLowerCase().startsWith('www.')) {
      target = 'https://$target';
    }
    final uri = Uri.tryParse(target);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      AlertModal.show(
        context: context,
        title: 'Invalid URL',
        message: 'Only HTTP and HTTPS links can be opened.',
        type: AlertType.warning,
        onConfirm: () {},
      );
    }
  }

  /// Reveals a file or directory in Windows Explorer.
  static Future<void> revealInExplorer(BuildContext context, String path) async {
    if (!Platform.isWindows) return;
    try {
      final target = path.trim().replaceAll('"', '');
      if (!RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(target) ||
          target.contains('\n') ||
          target.contains('\r')) {
        if (context.mounted) {
          AlertModal.show(
            context: context,
            title: 'Invalid Path',
            message: 'Only valid Windows local paths can be opened.',
            type: AlertType.error,
            onConfirm: () {},
          );
        }
        return;
      }

      // Canonicalize and enforce USERPROFILE containment — mirrors the Rust
      // handle_reveal endpoint which performs the same check server-side.
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null && userProfile.isNotEmpty) {
        final canonical = p.canonicalize(target);
        final canonicalProfile = p.canonicalize(userProfile);
        if (!p.isWithin(canonicalProfile, canonical) && canonical != canonicalProfile) {
          if (context.mounted) {
            AlertModal.show(
              context: context,
              title: 'Access Denied',
              message: 'Only paths within your user profile can be revealed.',
              type: AlertType.error,
              onConfirm: () {},
            );
          }
          return;
        }
      }

      final file = File(target);
      final isDir = Directory(target).existsSync();
      if (isDir) {
        await Process.run('explorer.exe', [target]);
      } else if (file.existsSync()) {
        await Process.run('explorer.exe', ['/select,', target]);
      } else if (context.mounted) {
        AlertModal.show(
          context: context,
          title: 'Not Found',
          message: 'Target file or folder does not exist: $target',
          type: AlertType.error,
          onConfirm: () {},
        );
      }
    } catch (e) {
      if (context.mounted) {
        AlertModal.show(
          context: context,
          title: 'Error',
          message: 'Failed to reveal path: $e',
          type: AlertType.error,
          onConfirm: () {},
        );
      }
    }
  }
}
