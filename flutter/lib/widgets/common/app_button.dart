import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

enum ButtonVariant { primary, outline, ghost }

enum ButtonSize { sm, md, lg }

enum ButtonSemantic { defaultSemantic, danger, success, warning }

class AppButton extends StatefulWidget {
  final VoidCallback? onClick;
  final ButtonVariant variant;
  final ButtonSize size;
  final ButtonSemantic semantic;
  final Widget child;
  final bool disabled;
  final double? width;

  const AppButton({
    super.key,
    required this.onClick,
    required this.child,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.md,
    this.semantic = ButtonSemantic.defaultSemantic,
    this.disabled = false,
    this.width,
  });

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = !widget.disabled && widget.onClick != null;

    EdgeInsets padding;
    TextStyle textStyle;
    double radius = 32.0;

    switch (widget.size) {
      case ButtonSize.sm:
        padding = const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        );
        textStyle = AppTypography.caption.copyWith(fontWeight: FontWeight.w600);
        radius = 24.0;
        break;
      case ButtonSize.lg:
        padding = const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        );
        textStyle = AppTypography.body.copyWith(fontWeight: FontWeight.w600);
        radius = 32.0;
        break;
      case ButtonSize.md:
        padding = const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        );
        textStyle = AppTypography.body.copyWith(fontWeight: FontWeight.w500);
        radius = 28.0;
        break;
    }

    Color bgColor = Colors.transparent;
    Color borderColor = Colors.transparent;
    Color fgColor = AppColors.neutral12;

    switch (widget.variant) {
      case ButtonVariant.primary:
        if (widget.semantic == ButtonSemantic.danger) {
          bgColor = _hovered ? AppColors.errorHover : AppColors.errorBase;
          fgColor = AppColors.neutral13;
        } else if (widget.semantic == ButtonSemantic.success) {
          bgColor = _hovered ? AppColors.successHover : AppColors.successBase;
          fgColor = AppColors.neutral1;
        } else if (widget.semantic == ButtonSemantic.warning) {
          bgColor = _hovered ? AppColors.warningHover : AppColors.warningBase;
          fgColor = AppColors.neutral1;
        } else {
          bgColor = _hovered ? AppColors.primaryHover : AppColors.primaryBase;
          fgColor = AppColors.neutral13;
        }
        break;
      case ButtonVariant.outline:
        bgColor = _hovered ? AppColors.neutral3 : Colors.transparent;
        borderColor = _hovered ? AppColors.neutral6 : AppColors.neutral5;
        if (widget.semantic == ButtonSemantic.danger) {
          fgColor = _hovered ? AppColors.errorLight : AppColors.errorBase;
          if (_hovered) {
            bgColor = AppColors.errorDark;
            borderColor = AppColors.errorBase;
          }
        } else if (widget.semantic == ButtonSemantic.success) {
          fgColor = _hovered ? AppColors.successLight : AppColors.successBase;
          if (_hovered) {
            bgColor = AppColors.successDark;
            borderColor = AppColors.successBase;
          }
        } else if (widget.semantic == ButtonSemantic.warning) {
          fgColor = _hovered ? AppColors.warningLight : AppColors.warningBase;
          if (_hovered) {
            bgColor = AppColors.warningDark;
            borderColor = AppColors.warningBase;
          }
        } else {
          fgColor = _hovered ? AppColors.neutral13 : AppColors.neutral11;
        }
        break;
      case ButtonVariant.ghost:
        bgColor = _hovered ? AppColors.neutral3 : Colors.transparent;
        fgColor = _hovered ? AppColors.neutral13 : AppColors.neutral11;
        break;
    }

    if (!isEnabled) {
      bgColor = widget.variant == ButtonVariant.primary
          ? AppColors.neutral4
          : Colors.transparent;
      borderColor = widget.variant == ButtonVariant.outline
          ? AppColors.neutral3
          : Colors.transparent;
      fgColor = AppColors.neutral8;
    }

    return MouseRegion(
      onEnter: (_) => isEnabled ? setState(() => _hovered = true) : null,
      onExit: (_) => isEnabled ? setState(() => _hovered = false) : null,
      cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: isEnabled ? widget.onClick : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: widget.width,
          padding: padding,
          decoration: ShapeDecoration(
            color: bgColor,
            shape: ContinuousRectangleBorder(
              borderRadius: BorderRadius.circular(radius),
              side: borderColor != Colors.transparent
                  ? BorderSide(color: borderColor)
                  : BorderSide.none,
            ),
          ),
          child: DefaultTextStyle(
            style: textStyle.copyWith(color: fgColor),
            child: IconTheme(
              data: IconThemeData(
                color: fgColor,
                size: widget.size == ButtonSize.sm ? 14 : 18,
              ),
              child: Center(
                widthFactor: widget.width != null ? null : 1.0,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
