import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/app_button.dart';

class EmptyFeedView extends StatelessWidget {
  final ClipboardController? controller;

  const EmptyFeedView({super.key, this.controller});

  @override
  Widget build(BuildContext context) {
    PhosphorDuotoneIconData icon = PhosphorIconsDuotone.placeholder;
    Color iconColor = AppColors.neutral6;
    String title = 'No Clips Captured';
    String description =
        'Start copying text or taking screenshots to build up your history.';
    VoidCallback? onAction;
    String? actionLabel;

    final ctrl = controller;
    if (ctrl != null) {
      if (ctrl.filterPinned) {
        icon = PhosphorIconsDuotone.pushPin;
        iconColor = AppColors.warningBase;
        title = 'No Pinned Clips';
        description = 'None of your clips are currently pinned to the top.';
        onAction = () => ctrl.toggleFilterPinned();
        actionLabel = 'Show All Clips';
      } else if (ctrl.filterSaved) {
        icon = PhosphorIconsDuotone.bookmarkSimple;
        iconColor = AppColors.successBase;
        title = 'No Saved Clips';
        description = 'None of your clips are currently saved.';
        onAction = () => ctrl.toggleFilterSaved();
        actionLabel = 'Show All Clips';
      } else if (ctrl.query.isNotEmpty) {
        icon = PhosphorIconsDuotone.magnifyingGlass;
        iconColor = AppColors.neutral6;
        title = 'No Clips Found';
        description = 'No clips match "${ctrl.query}".';
        onAction = () => ctrl.setQuery('');
        actionLabel = 'Clear Search';
      } else if (ctrl.selectedTagFilter != null) {
        icon = PhosphorIconsDuotone.tag;
        iconColor = AppColors.neutral6;
        title = 'No ${ctrl.selectedTagFilter} Clips';
        description = 'No clips found with tag "${ctrl.selectedTagFilter}".';
        onAction = () => ctrl.setTagFilter(null);
        actionLabel = 'Show All Tags';
      }
    }

    return Center(
      child: Container(
        margin: AppSpacing.paddingXl,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.xxxxl,
        ),
        decoration: ShapeDecoration(
          color: AppColors.neutral2,
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.circular(32),
            side: const BorderSide(
              color: AppColors.neutral4,
              style: BorderStyle.solid,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PhosphorIcon(
              icon,
              size: 64,
              color: iconColor,
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              title,
              style: AppTypography.heading6.copyWith(
                color: AppColors.neutral11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              description,
              style: AppTypography.caption.copyWith(color: AppColors.neutral8),
              textAlign: TextAlign.center,
            ),
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppButton(
                variant: ButtonVariant.outline,
                size: ButtonSize.sm,
                onClick: onAction,
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
