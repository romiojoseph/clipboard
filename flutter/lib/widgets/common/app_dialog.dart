import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_icon_button.dart';

class AppDialog extends StatelessWidget {
  final double width;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final double borderRadius;
  final double borderWidth;
  final bool useSquircle;

  const AppDialog({
    super.key,
    required this.child,
    this.width = 500,
    this.constraints,
    this.padding = AppSpacing.paddingXl,
    this.borderRadius = 32,
    this.borderWidth = 1.0,
    this.useSquircle = true,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: width,
          constraints: constraints,
          padding: padding,
          clipBehavior: Clip.antiAlias,
          decoration: ShapeDecoration(
            color: AppColors.neutral2,
            shape: useSquircle
                ? ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(borderRadius),
                    side: BorderSide(
                      color: AppColors.neutral4,
                      width: borderWidth,
                    ),
                  )
                : RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(borderRadius),
                    side: BorderSide(
                      color: AppColors.neutral4,
                      width: borderWidth,
                    ),
                  ),
            shadows: const [
              BoxShadow(
                color: Colors.black87,
                blurRadius: 30,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class AppDialogHeader extends StatelessWidget {
  final String? title;
  final Widget? titleWidget;
  final TextStyle? titleStyle;
  final Widget? trailing;
  final VoidCallback? onClose;
  final EdgeInsetsGeometry padding;
  final bool showDivider;

  const AppDialogHeader({
    super.key,
    this.title,
    this.titleWidget,
    this.titleStyle,
    this.trailing,
    this.onClose,
    this.padding = EdgeInsets.zero,
    this.showDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (titleWidget != null)
          titleWidget!
        else if (title != null)
          Expanded(
            child: Text(
              title!,
              style: titleStyle ?? AppTypography.heading5.copyWith(color: AppColors.neutral12),
              overflow: TextOverflow.ellipsis,
            ),
          )
        else
          const Spacer(),
        ?trailing,
        if (onClose != null)
          AppIconButton(
            icon: PhosphorIconsBold.x,
            tooltip: 'Close',
            iconColor: AppColors.neutral10,
            hoverColor: AppColors.neutral4,
            onTap: onClose!,
          ),
      ],
    );

    if (showDivider) {
      return Container(
        padding: padding,
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.neutral3, width: 1)),
        ),
        child: content,
      );
    }

    return Padding(
      padding: padding,
      child: content,
    );
  }
}

class AppDialogFooter extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const AppDialogFooter({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    this.borderRadius = 32,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: const BoxDecoration(
        color: AppColors.neutral1,
        border: Border(
          top: BorderSide(color: AppColors.neutral3, width: 1),
        ),
      ),
      child: child,
    );
  }
}
