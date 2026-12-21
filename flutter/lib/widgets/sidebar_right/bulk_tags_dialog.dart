import 'package:material_ui/material_ui.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../common/alert_modal.dart';
import '../common/app_button.dart';
import '../common/app_checkbox.dart';
import '../common/app_dialog.dart';
import '../common/app_toast.dart';

class BulkTagsDialog extends StatefulWidget {
  final ClipboardController controller;

  const BulkTagsDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, ClipboardController controller) {
    return showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => BulkTagsDialog(controller: controller),
    );
  }

  @override
  State<BulkTagsDialog> createState() => _BulkTagsDialogState();
}

class _BulkTagsDialogState extends State<BulkTagsDialog> {
  final Map<String, BulkTagState> _pendingTags = {};

  @override
  void initState() {
    super.initState();
    final selectedClips = widget.controller.clips
        .where((c) => widget.controller.selectedIds.contains(c.id))
        .toList();

    for (final tag in AppConstants.availableTags) {
      final count = selectedClips.where((c) => c.tagList.contains(tag)).length;
      if (count == selectedClips.length && selectedClips.isNotEmpty) {
        _pendingTags[tag] = BulkTagState.all;
      } else if (count > 0) {
        _pendingTags[tag] = BulkTagState.some;
      } else {
        _pendingTags[tag] = BulkTagState.none;
      }
    }
  }

  void _toggle(String tag) {
    final current = _pendingTags[tag] ?? BulkTagState.none;
    setState(() {
      if (current == BulkTagState.all || current == BulkTagState.some) {
        _pendingTags[tag] = BulkTagState.none;
      } else {
        _pendingTags[tag] = BulkTagState.all;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      width: 320,
      constraints: const BoxConstraints(maxHeight: 440),
      padding: AppSpacing.paddingMd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Assign Tags (${widget.controller.selectedIds.length} clips)',
            style: AppTypography.heading6.copyWith(color: AppColors.neutral12),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(color: AppColors.neutral3),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: AppConstants.availableTags.map((tag) {
                final state = _pendingTags[tag] ?? BulkTagState.none;
                final isActive = state == BulkTagState.all;
                final isPartial = state == BulkTagState.some;
                final bool? checkboxVal = isActive ? true : (isPartial ? null : false);

                return InkWell(
                  onTap: () => _toggle(tag),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        AppCheckbox(
                          value: checkboxVal,
                          onChanged: (_) => _toggle(tag),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          tag,
                          style: AppTypography.body.copyWith(
                            color: isActive ? AppColors.primaryAccent : AppColors.neutral11,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(color: AppColors.neutral3),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.outline,
                onClick: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton(
                size: ButtonSize.sm,
                variant: ButtonVariant.primary,
                onClick: () async {
                  final count = widget.controller.selectedIds.length;
                  Navigator.of(context).pop();
                  await widget.controller.bulkApplyTags(_pendingTags);
                  if (context.mounted) {
                    AppToast.show(
                      context: context,
                      title: 'Tags Updated',
                      message: 'Updated tags for $count clip(s).',
                      type: AlertType.success,
                    );
                  }
                },
                child: const Text('OK'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

