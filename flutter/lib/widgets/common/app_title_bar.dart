import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:window_manager/window_manager.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/window_utils.dart';
import 'alert_modal.dart';
import 'app_toast.dart';
import 'app_tooltip.dart';

class AppTitleBar extends StatefulWidget {
  final ClipboardController? controller;

  const AppTitleBar({super.key, this.controller});

  @override
  State<AppTitleBar> createState() => _AppTitleBarState();
}

class _AppTitleBarState extends State<AppTitleBar> {
  Window? _window;
  ListenerId? _windowListenerId;
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      _windowListenerId = WindowManager.instance.addListener(_onWindowEvent);
      final window = currentWindow();
      _window = window;
      if (window != null) {
        _isMaximized = window.isMaximized;
      }
    }
  }

  @override
  void dispose() {
    final listenerId = _windowListenerId;
    if (listenerId != null) {
      WindowManager.instance.removeListener(listenerId);
    }
    super.dispose();
  }

  void _onWindowEvent(WindowEvent event) {
    if (!mounted) return;
    if (event is WindowMaximizedEvent) {
      setState(() => _isMaximized = true);
    } else if (event is WindowRestoredEvent) {
      final window = _window ?? currentWindow();
      _window = window;
      setState(() => _isMaximized = window?.isMaximized ?? false);
    }
  }

  Window? _resolveWindow() {
    final window = _window ?? currentWindow();
    _window = window;
    return window;
  }

  void _handleMinimize() {
    _resolveWindow()?.minimize();
  }

  void _handleMaximizeRestore() {
    final window = _resolveWindow();
    if (window == null) return;
    if (window.isMaximized) {
      window.unmaximize();
    } else {
      window.maximize();
    }
  }

  void _handleClose() {
    final window = _resolveWindow();
    if (window != null) {
      window.close();
    } else {
      exit(0);
    }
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

          // Right: macOS-style traffic-light window controls
          if (Platform.isWindows)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TrafficLightButton(
                    key: const ValueKey('titlebar-minimize'),
                    dotKey: const ValueKey('titlebar-minimize-dot'),
                    glyphKey: const ValueKey('titlebar-minimize-glyph'),
                    color: AppColors.trafficLightYellow,
                    glyphColor: AppColors.trafficLightYellowGlyph,
                    glyph: PhosphorIconsBold.minus,
                    tooltip: 'Minimize',
                    onTap: _handleMinimize,
                  ),
                  _TrafficLightButton(
                    key: const ValueKey('titlebar-maximize'),
                    dotKey: const ValueKey('titlebar-maximize-dot'),
                    glyphKey: const ValueKey('titlebar-maximize-glyph'),
                    color: AppColors.trafficLightGreen,
                    glyphColor: AppColors.trafficLightGreenGlyph,
                    glyph: _isMaximized
                        ? PhosphorIconsBold.arrowsInSimple
                        : PhosphorIconsBold.arrowsOutSimple,
                    tooltip: _isMaximized ? 'Restore' : 'Maximize',
                    onTap: _handleMaximizeRestore,
                  ),
                  _TrafficLightButton(
                    key: const ValueKey('titlebar-close'),
                    dotKey: const ValueKey('titlebar-close-dot'),
                    glyphKey: const ValueKey('titlebar-close-glyph'),
                    color: AppColors.trafficLightRed,
                    glyphColor: AppColors.trafficLightRedGlyph,
                    glyph: PhosphorIconsBold.x,
                    tooltip: 'Close',
                    onTap: _handleClose,
                  ),
                ],
              ),
            ),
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

class _TrafficLightButton extends StatefulWidget {
  final Color color;
  final Color glyphColor;
  final IconData glyph;
  final String tooltip;
  final VoidCallback onTap;
  final Key? dotKey;
  final Key? glyphKey;

  const _TrafficLightButton({
    super.key,
    required this.color,
    required this.glyphColor,
    required this.glyph,
    required this.tooltip,
    required this.onTap,
    this.dotKey,
    this.glyphKey,
  });

  @override
  State<_TrafficLightButton> createState() => _TrafficLightButtonState();
}

class _TrafficLightButtonState extends State<_TrafficLightButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return AppTooltip(
      text: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: 20,
            height: 20,
            child: Center(
              child: Container(
                key: widget.dotKey,
                width: 12,
                height: 12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                ),
                child: _hovered
                    ? Icon(
                        widget.glyph,
                        key: widget.glyphKey,
                        size: 8,
                        color: widget.glyphColor,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
