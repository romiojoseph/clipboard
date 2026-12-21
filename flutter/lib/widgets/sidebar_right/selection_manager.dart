import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../services/export_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/alert_modal.dart';
import '../common/app_button.dart';
import '../common/app_toast.dart';
import '../common/app_tooltip.dart';
import 'bulk_tags_dialog.dart';

class SelectionManager extends StatelessWidget {
  final ClipboardController controller;

  const SelectionManager({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final selectedCount = controller.selectedIds.length;
    final hasSelection = selectedCount > 0;
    final selectedClips = controller.clips
        .where((c) => controller.selectedIds.contains(c.id))
        .toList();
    final allSelectedPinned =
        hasSelection && selectedClips.isNotEmpty && selectedClips.every((c) => c.pinned);
    final allSelectedSaved =
        hasSelection && selectedClips.isNotEmpty && selectedClips.every((c) => c.saved);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasSelection) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$selectedCount selected',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.neutral11.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppTooltip(
                  text: 'Clear selection',
                  child: _ClearTextButton(
                    onTap: () => controller.clearSelection(),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Vertical layout for action buttons
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SelectionActionButton(
              icon: PhosphorIconsDuotone.copy,
              label: 'Copy to Clipboard',
              disabled: !hasSelection,
              onClick: () async {
                await controller.bulkCopy();
                if (context.mounted) {
                  AlertModal.show(
                    context: context,
                    title: 'Copied',
                    message: 'Copied $selectedCount clip(s) to clipboard.',
                    type: AlertType.success,
                    onConfirm: () {},
                  );
                }
              },
            ),
            const SizedBox(height: 6),
            _SelectionActionButton(
              icon: allSelectedPinned
                  ? PhosphorIconsFill.pushPin
                  : PhosphorIconsDuotone.pushPin,
              label: allSelectedPinned ? 'Unpin from Top' : 'Pin to Top',
              disabled: !hasSelection,
              onClick: () async {
                final pinned = await controller.bulkPin();
                if (context.mounted) {
                  AlertModal.show(
                    context: context,
                    title: pinned ? 'Pinned' : 'Unpinned',
                    message: pinned
                        ? 'Pinned $selectedCount clip(s) to top.'
                        : 'Unpinned $selectedCount clip(s).',
                    type: AlertType.pin,
                    onConfirm: () {},
                  );
                }
              },
            ),
            const SizedBox(height: 6),
            _SelectionActionButton(
              icon: allSelectedSaved
                  ? PhosphorIconsFill.bookmarkSimple
                  : PhosphorIconsDuotone.bookmarkSimple,
              label: allSelectedSaved ? 'Remove from Saved' : 'Add to Saved',
              disabled: !hasSelection,
              onClick: () async {
                final saved = await controller.bulkSave();
                if (context.mounted) {
                  AlertModal.show(
                    context: context,
                    title: saved ? 'Saved' : 'Removed from Saved',
                    message: saved
                        ? 'Added $selectedCount clip(s) to saved.'
                        : 'Removed $selectedCount clip(s) from saved.',
                    type: AlertType.success,
                    onConfirm: () {},
                  );
                }
              },
            ),
            const SizedBox(height: 6),
            _SelectionActionButton(
              icon: PhosphorIconsDuotone.tag,
              label: 'Assign Tags',
              disabled: !hasSelection,
              onClick: () => BulkTagsDialog.show(context, controller),
            ),
            const SizedBox(height: 6),
            _SelectionActionButton(
              icon: PhosphorIconsDuotone.export,
              label: 'Export to File',
              disabled: !hasSelection,
              onClick: () async {
                final selectedClips = controller.clips
                    .where((c) => controller.selectedIds.contains(c.id))
                    .toList();
                final success = await ExportService.exportClips(
                  clips: selectedClips,
                );
                if (success && context.mounted) {
                  AlertModal.show(
                    context: context,
                    title: 'Exported',
                    message: 'Exported $selectedCount clip(s) successfully.',
                    type: AlertType.info,
                    onConfirm: () {},
                  );
                }
              },
            ),
            const SizedBox(height: 6),
            _SelectionActionButton(
              icon: PhosphorIconsDuotone.gitMerge,
              label: 'Merge Clips',
              disabled: selectedCount < 2,
              onClick: () {
                AlertModal.show(
                  context: context,
                  title: 'Merge Clips',
                  message:
                      'Merge $selectedCount clips into one? The originals will be deleted.',
                  type: AlertType.warning,
                  confirmLabel: 'Merge',
                  cancelLabel: 'Cancel',
                  onConfirm: () async {
                    await controller.bulkMerge();
                    if (context.mounted) {
                      AppToast.show(
                        context: context,
                        title: 'Merged',
                        message: 'Merged $selectedCount clips into a new clip.',
                        type: AlertType.info,
                      );
                    }
                  },
                );
              },
            ),
            const SizedBox(height: 6),
            _SelectionActionButton(
              icon: PhosphorIconsDuotone.trash,
              label: 'Delete Selected',
              disabled: !hasSelection,
              semantic: hasSelection
                  ? ButtonSemantic.danger
                  : ButtonSemantic.defaultSemantic,
              onClick: () {
                AlertModal.show(
                  context: context,
                  title: 'Bulk Delete',
                  message:
                      'Are you sure you want to delete $selectedCount selected clip(s)?',
                  type: AlertType.error,
                  confirmLabel: 'Delete',
                  cancelLabel: 'Cancel',
                  onConfirm: () async {
                    await controller.bulkDelete();
                    AppToast.show(
                      title: 'Deleted',
                      message: 'Deleted $selectedCount clip(s).',
                      type: AlertType.error,
                    );
                  },
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _SelectionActionButton extends StatelessWidget {
  final Object icon;
  final String label;
  final bool disabled;
  final ButtonSemantic semantic;
  final VoidCallback onClick;

  const _SelectionActionButton({
    required this.icon,
    required this.label,
    required this.onClick,
    this.disabled = false,
    this.semantic = ButtonSemantic.defaultSemantic,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton(
      width: double.infinity,
      size: ButtonSize.sm,
      variant: ButtonVariant.outline,
      semantic: semantic,
      disabled: disabled,
      onClick: onClick,
      child: Row(
        children: [
          PhosphorIcon(icon, size: 16),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClearTextButton extends StatefulWidget {
  final VoidCallback onTap;

  const _ClearTextButton({required this.onTap});

  @override
  State<_ClearTextButton> createState() => _ClearTextButtonState();
}

class _ClearTextButtonState extends State<_ClearTextButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: 2,
          ),
          child: Text(
            'Clear',
            style: AppTypography.caption.copyWith(
              color: _hovered ? AppColors.primaryHover : AppColors.neutral10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
