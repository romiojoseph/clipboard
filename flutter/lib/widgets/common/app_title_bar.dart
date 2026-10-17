import 'dart:io';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:window_manager/window_manager.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'alert_modal.dart';
import 'app_toast.dart';
import 'app_tooltip.dart';

class AppTitleBar extends StatefulWidget {
  final ClipboardController? controller;

  const AppTitleBar({super.key, this.controller});

  @override
  State<AppTitleBar> createState() => _AppTitleBarState();
}

class _AppTitleBarState extends State<AppTitleBar> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      windowManager.addListener(this);
      _checkMaximized();
    }
  }

  @override
  void dispose() {
    if (Platform.isWindows) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  Future<void> _checkMaximized() async {
    final max = await windowManager.isMaximized();
    if (mounted) setState(() => _isMaximized = max);
  }

  @override
  void onWindowMaximize() {
    setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    setState(() => _isMaximized = false);
  }

  Future<void> _handleMinimize() async {
    await windowManager.minimize();
  }

  Future<void> _handleMaximizeRestore() async {
    final max = await windowManager.isMaximized();
    if (max) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  Future<void> _handleClose() async {
    await windowManager.destroy();
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: const BoxDecoration(
        color: AppColors.neutral1,
        border: Border(bottom: BorderSide(color: AppColors.neutral3, width: 2)),
      ),
      child: Row(
        children: [
          // Left: Brand Logo
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.sm,
            ),
            child: Image.asset(
              'assets/logo.png',
              height: 18,
              fit: BoxFit.contain,
              semanticLabel: 'Clipboard Logo',
            ),
          ),

          // Center: Draggable Title Bar Area
          Expanded(
            child: DragToMoveArea(
              child: Container(
                color: Colors.transparent,
                height: double.infinity,
              ),
            ),
          ),

          // Daemon Status & Start Action
          if (widget.controller != null) ...[
            _DaemonStatusControl(controller: widget.controller!),
            const SizedBox(width: AppSpacing.sm),
          ],

          // Right: Window Control Buttons (Minimize, Maximize/Restore, Close)
          if (Platform.isWindows) ...[
            _TitleBarButton(
              icon: PhosphorIconsRegular.minus,
              tooltip: 'Minimize',
              onTap: _handleMinimize,
            ),
            _TitleBarButton(
              icon: _isMaximized
                  ? PhosphorIconsRegular.cornersIn
                  : PhosphorIconsRegular.square,
              tooltip: _isMaximized ? 'Restore' : 'Maximize',
              onTap: _handleMaximizeRestore,
            ),
            _TitleBarButton(
              icon: PhosphorIconsRegular.x,
              tooltip: 'Close',
              isClose: true,
              onTap: _handleClose,
            ),
          ],
        ],
      ),
    );
  }
}

class _DaemonStatusControl extends StatefulWidget {
  final ClipboardController controller;

  const _DaemonStatusControl({required this.controller});

  @override
  State<_DaemonStatusControl> createState() => _DaemonStatusControlState();
}

class _DaemonStatusControlState extends State<_DaemonStatusControl> {
  bool _hovered = false;

  Future<void> _startDaemon() async {
    final success = await widget.controller.startDaemon();
    if (mounted) {
      if (success) {
        AppToast.show(
          context: context,
          title: 'Daemon Started',
          message: 'Background clipboard watcher is active.',
          type: AlertType.success,
        );
      } else {
        AppToast.show(
          context: context,
          title: 'Start Failed',
          message: 'Could not launch background daemon (Clipboard.exe).',
          type: AlertType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final isRunning = widget.controller.daemonRunning;
        final isStarting = widget.controller.daemonStarting;

        if (isRunning) {
          return const SizedBox.shrink();
        }

        final bg = AppColors.warningBase.withValues(
          alpha: _hovered ? 0.2 : 0.12,
        );
        final border = AppColors.warningBase.withValues(alpha: 0.4);

        return AppTooltip(
          text: isStarting
              ? 'Starting background daemon...'
              : 'Daemon is offline. Click to start background watcher.',
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            cursor: isStarting
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            child: GestureDetector(
              onTap: isStarting ? null : _startDaemon,
              child: Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: ShapeDecoration(
                  color: bg,
                  shape: ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: border, width: 1.6),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isStarting) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: AppColors.warningBase,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Starting...',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.warningBase,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ] else ...[
                      const Icon(
                        PhosphorIconsFill.circle,
                        size: 13,
                        color: AppColors.warningBase,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Start Service',
                        style: AppTypography.label.copyWith(
                          color: AppColors.warningBase,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TitleBarButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isClose;

  const _TitleBarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isClose = false,
  });

  @override
  State<_TitleBarButton> createState() => _TitleBarButtonState();
}

class _TitleBarButtonState extends State<_TitleBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    Color bgColor = Colors.transparent;
    Color iconColor = AppColors.neutral10;

    if (_hovered) {
      if (widget.isClose) {
        bgColor = AppColors.errorBase;
        iconColor = AppColors.neutral13;
      } else {
        bgColor = AppColors.neutral4;
        iconColor = AppColors.neutral13;
      }
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Tooltip(
          message: widget.tooltip,
          waitDuration: const Duration(milliseconds: 600),
          child: Container(
            width: 44,
            height: double.infinity,
            color: bgColor,
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 14, color: iconColor),
          ),
        ),
      ),
    );
  }
}
