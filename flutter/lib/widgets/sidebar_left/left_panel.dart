import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../../utils/tag_icons.dart';
import 'tag_filter_item.dart';

class LeftPanel extends StatelessWidget {
  final ClipboardController controller;

  const LeftPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final tagCounts = controller.tagCounts;

    return Container(
      width: 175,
      decoration: const BoxDecoration(
        color: AppColors.neutral2,
        border: Border(right: BorderSide(color: AppColors.neutral3, width: 1)),
      ),
      padding: const EdgeInsets.only(
        left: AppSpacing.sm,
        right: AppSpacing.sm,
        top: AppSpacing.xxxs,
        bottom: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Scrollable Tags List
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                TagFilterItem(
                  label: 'All Tags',
                  icon: PhosphorIconsDuotone.tag,
                  activeIcon: PhosphorIconsFill.tag,
                  count: controller.allClipsCount,
                  isActive: controller.selectedTagFilter == null,
                  onTap: () => controller.setTagFilter(null),
                ),
                const SizedBox(height: 2),
                ...AppConstants.availableTags.map((tag) {
                  final count = tagCounts[tag] ?? 0;
                  if (count == 0) return const SizedBox.shrink();

                  return Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: TagFilterItem(
                      label: tag,
                      icon: TagIcons.getDuotoneIcon(tag),
                      activeIcon: TagIcons.getFillIcon(tag),
                      count: count,
                      isActive: controller.selectedTagFilter == tag,
                      onTap: () => controller.setTagFilter(tag),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
