import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../../utils/number_formatter.dart';
import '../../utils/system_actions.dart';
import '../common/alert_modal.dart';
import '../common/app_button.dart';
import '../common/app_toast.dart';
import '../common/app_tooltip.dart';
import 'manual_clip_dialog.dart';
import 'search_bar_widget.dart';
import 'selection_manager.dart';
import 'sort_tabs.dart';

class RightPanel extends StatelessWidget {
  final ClipboardController controller;

  const RightPanel({super.key, required this.controller});

  void _handleClearAll(BuildContext context) {
    AlertModal.show(
      context: context,
      title: 'Clear All Unsaved',
      message: 'Clear all unsaved clips? Pinned and saved clips will be kept.',
      type: AlertType.warning,
      confirmLabel: 'Yes',
      cancelLabel: 'No',
      onConfirm: () async {
        await controller.clearAllUnsaved();
        if (context.mounted) {
          AppToast.show(
            context: context,
            title: 'Cleared',
            message: 'All unsaved clips cleared.',
            type: AlertType.error,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 270,
      decoration: const BoxDecoration(
        color: AppColors.neutral2,
        border: Border(left: BorderSide(color: AppColors.neutral3, width: 1)),
      ),
      padding: const EdgeInsets.only(
        left: AppSpacing.sm,
        right: AppSpacing.sm,
        top: AppSpacing.sm,
        bottom: AppSpacing.md,
      ),
      child: Column(
        children: [
          // Scrollable top section
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // Top row: Add Clip + Clear All
                Row(
                  children: [
                    Expanded(
                      child: AppTooltip(
                        text: 'Add a new clip manually',
                        child: AppButton(
                          variant: ButtonVariant.primary,
                          onClick: () =>
                              ManualClipDialog.show(context, controller),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(PhosphorIconsFill.plusCircle),
                              SizedBox(width: 8),
                              Text('Add Clip'),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    AppTooltip(
                      text: 'Remove all unsaved clips',
                      child: AppButton(
                        variant: ButtonVariant.outline,
                        onClick: () => _handleClearAll(context),
                        child: const PhosphorIcon(PhosphorIconsDuotone.broom, size: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Total Clips Stats
                Row(
                  children: [
                    Text(
                      NumberFormatter.formatClipsCaptured(
                        controller.allClipsCount,
                      ),
                      style: AppTypography.body.copyWith(
                        color: AppColors.neutral11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Search Bar
                SearchBarWidget(
                  query: controller.query,
                  onQueryChange: controller.setQuery,
                ),
                const SizedBox(height: AppSpacing.sm),

                // Sort Tabs
                SortTabs(
                  currentSort: controller.sortBy,
                  onSortChange: controller.setSortBy,
                ),
                const SizedBox(height: AppSpacing.sm),

                // Selection Manager
                SelectionManager(controller: controller),
              ],
            ),
          ),

          // Open Source Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Clipboard ${AppConstants.appVersion}',
                  style: AppTypography.label.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutral11.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'This app is free & open source.',
                  style: AppTypography.tagline.copyWith(
                    color: AppColors.neutral9,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  size: ButtonSize.sm,
                  variant: ButtonVariant.outline,
                  onClick: () =>
                      SystemActions.openUrl(context, AppConstants.githubUrl),
                  child: const Text('Check for Updates'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
