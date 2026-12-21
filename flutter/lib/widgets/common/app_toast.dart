import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'alert_modal.dart';
import 'app_icon_button.dart';

class AppToast {
  AppToast._();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static OverlayEntry? _currentEntry;

  static void show({
    BuildContext? context,
    required String message,
    String? title,
    AlertType type = AlertType.success,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    if (_currentEntry != null && _currentEntry!.mounted) {
      _currentEntry!.remove();
      _currentEntry = null;
    }

    final targetContext = context ?? navigatorKey.currentContext;
    if (targetContext == null) return;

    final overlay = Overlay.maybeOf(targetContext, rootOverlay: true) ??
        navigatorKey.currentState?.overlay;
    if (overlay == null) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _ToastOverlay(
        title: title,
        message: message,
        type: type,
        duration: duration,
        onDismiss: () {
          if (entry.mounted) {
            entry.remove();
            if (_currentEntry == entry) _currentEntry = null;
          }
        },
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
  }
}

class _ToastOverlay extends StatefulWidget {
  final String? title;
  final String message;
  final AlertType type;
  final Duration duration;
  final VoidCallback onDismiss;

  const _ToastOverlay({
    this.title,
    required this.message,
    required this.type,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_ToastOverlay> createState() => _ToastOverlayState();
}

class _ToastOverlayState extends State<_ToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );

    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();

    _dismissTimer = Timer(widget.duration, () {
      if (mounted) {
        _controller.reverse().then((_) {
          widget.onDismiss();
        });
      }
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _dismissNow() {
    _dismissTimer?.cancel();
    if (_controller.isAnimating) return;
    _controller.reverse().then((_) {
      widget.onDismiss();
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color accentColor = switch (widget.type) {
      AlertType.success => AppColors.successBase,
      AlertType.warning => AppColors.warningBase,
      AlertType.error => AppColors.errorBase,
      AlertType.info => AppColors.primary300,
      AlertType.pin => AppColors.warningBase,
    };

    final IconData icon = switch (widget.type) {
      AlertType.success => PhosphorIconsFill.checkCircle,
      AlertType.warning => PhosphorIconsFill.warning,
      AlertType.error => PhosphorIconsFill.xCircle,
      AlertType.info => PhosphorIconsFill.info,
      AlertType.pin => PhosphorIconsFill.pushPin,
    };

    final screenWidth = MediaQuery.of(context).size.width;
    final maxToastWidth = screenWidth * 0.65;

    return Positioned(
      bottom: 28,
      left: 0,
      right: 0,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: maxToastWidth,
                ),
                margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                clipBehavior: Clip.antiAlias,
                decoration: ShapeDecoration(
                  color: AppColors.neutral2,
                  shape: ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: const BorderSide(
                      color: AppColors.neutral5,
                      width: 1.0,
                    ),
                  ),
                  shadows: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.7),
                      blurRadius: 32,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: IntrinsicHeight(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Status Badge Icon with accent glow
                      Container(
                        width: 44,
                        height: double.infinity,
                        color: accentColor.withValues(alpha: 0.15),
                        child: Center(
                          child: Icon(icon, size: 24, color: accentColor),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      // Message Content
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (widget.title != null &&
                                  widget.title!.isNotEmpty)
                                Text(
                                  widget.title!,
                                  style: AppTypography.label.copyWith(
                                    color: AppColors.neutral12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              Text(
                                widget.message,
                                style: AppTypography.tagline.copyWith(
                                  color: AppColors.neutral11,
                                  fontWeight: FontWeight.w400,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),

                      // Quick dismiss button
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: AppIconButton(
                          icon: PhosphorIconsBold.x,
                          tooltip: 'Close',
                          size: 14,
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          iconColor: AppColors.neutral10,
                          hoverColor: AppColors.neutral4,
                          onTap: _dismissNow,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
