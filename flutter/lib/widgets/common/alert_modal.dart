import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_button.dart';
import 'app_dialog.dart';
import 'app_toast.dart';
import 'app_tooltip.dart';

enum AlertType { success, warning, error, info, pin }

class AlertModal extends StatelessWidget {
  final String title;
  final String message;
  final AlertType type;
  final String confirmLabel;
  final String? cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback? onCancel;

  const AlertModal({
    super.key,
    required this.title,
    required this.message,
    required this.type,
    this.confirmLabel = 'OK',
    this.cancelLabel,
    required this.onConfirm,
    this.onCancel,
  });

  static Future<void> show({
    required BuildContext context,
    required String title,
    required String message,
    AlertType type = AlertType.success,
    String confirmLabel = 'OK',
    String? cancelLabel,
    required VoidCallback onConfirm,
    VoidCallback? onCancel,
  }) {
    if (cancelLabel == null) {
      AppToast.show(
        context: context,
        title: title,
        message: message,
        type: type,
      );
      onConfirm();
      return Future.value();
    }

    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => AlertModal(
        title: title,
        message: message,
        type: type,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        onConfirm: () {
          Navigator.of(ctx).pop();
          onConfirm();
        },
        onCancel: () {
          Navigator.of(ctx).pop();
          onCancel?.call();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {

    return AppDialog(
      width: 440,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.subtitle.copyWith(
                    color: AppColors.neutral12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
                  style: AppTypography.body.copyWith(
                    color: AppColors.neutral10,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          AppDialogFooter(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (cancelLabel != null) ...[
                  AppTooltip(
                    text: cancelLabel!,
                    child: AppButton(
                      size: ButtonSize.sm,
                      variant: ButtonVariant.outline,
                      onClick: onCancel,
                      child: Text(cancelLabel!),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                AppTooltip(
                  text: confirmLabel,
                  child: AppButton(
                    size: ButtonSize.sm,
                    variant: ButtonVariant.primary,
                    semantic: type == AlertType.error
                        ? ButtonSemantic.danger
                        : type == AlertType.warning
                        ? ButtonSemantic.warning
                        : ButtonSemantic.defaultSemantic,
                    onClick: onConfirm,
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
