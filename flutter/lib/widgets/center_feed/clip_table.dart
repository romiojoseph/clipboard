import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../models/clip_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/date_formatter.dart';
import '../../utils/system_actions.dart';
import '../common/alert_modal.dart';
import '../common/app_checkbox.dart';
import '../common/app_icon_button.dart';
import '../common/app_toast.dart';
import '../common/app_tooltip.dart';
import 'clip_detail_modal.dart';
import 'clip_edit_modal.dart';
import 'empty_feed_view.dart';

class ClipTable extends StatefulWidget {
  final List<ClipModel> clips;
  final ClipboardController controller;

  const ClipTable({super.key, required this.clips, required this.controller});

  @override
  State<ClipTable> createState() => _ClipTableState();
}

class _ClipTableState extends State<ClipTable> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ClipTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller.query != widget.controller.query ||
        oldWidget.controller.selectedTagFilter !=
            widget.controller.selectedTagFilter ||
        oldWidget.controller.sortBy != widget.controller.sortBy ||
        oldWidget.controller.filterPinned != widget.controller.filterPinned ||
        oldWidget.controller.filterSaved != widget.controller.filterSaved) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (maxScroll - currentScroll < 500) {
      widget.controller.loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allSelected =
        widget.clips.isNotEmpty &&
        widget.clips.every((c) => widget.controller.selectedIds.contains(c.id));

    const double tableMinWidth = 760.0;

    return ColoredBox(
      color: AppColors.neutral0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = constraints.maxWidth < tableMinWidth
              ? tableMinWidth
              : constraints.maxWidth;

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                children: [
                  // Table Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.neutral1,
                      border: Border(
                        bottom: BorderSide(color: AppColors.neutral3, width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        // # Index Header
                        SizedBox(
                          width: 38,
                          child: Text(
                            '#',
                            style: AppTypography.label.copyWith(
                              color: AppColors.neutral10,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),

                        // Select Column Header
                        SizedBox(
                          width: 32,
                          child: Center(
                            child: AppTooltip(
                              text: allSelected ? 'Deselect all' : 'Select all',
                              child: AppCheckbox(
                                value: allSelected,
                                onChanged: widget.clips.isEmpty
                                    ? null
                                    : (_) => widget.controller.selectAll(),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),

                        // Pin Filter Header
                        _HeaderFilterIcon(
                          isActive: widget.controller.filterPinned,
                          activeIcon: PhosphorIconsFill.pushPin,
                          inactiveIcon: PhosphorIconsBold.pushPin,
                          activeColor: AppColors.warningBase,
                          activeTooltip: 'Show all (pinned filter active)',
                          inactiveTooltip: 'Filter pinned clips',
                          onTap: () => widget.controller.toggleFilterPinned(),
                        ),
                        const SizedBox(width: AppSpacing.xs),

                        // Save Filter Header
                        _HeaderFilterIcon(
                          isActive: widget.controller.filterSaved,
                          activeIcon: PhosphorIconsFill.bookmarkSimple,
                          inactiveIcon: PhosphorIconsBold.bookmarkSimple,
                          activeColor: AppColors.successBase,
                          activeTooltip: 'Show all (saved filter active)',
                          inactiveTooltip: 'Filter saved clips',
                          onTap: () => widget.controller.toggleFilterSaved(),
                        ),
                        const SizedBox(width: AppSpacing.sm),

                        // Content Header
                        Expanded(
                          child: Text(
                            'CLIPBOARD DATA',
                            style: AppTypography.label.copyWith(
                              color: AppColors.neutral10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),

                        // Tags Header
                        SizedBox(
                          width: 110,
                          child: Text(
                            'TAGS',
                            style: AppTypography.label.copyWith(
                              color: AppColors.neutral10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),

                        // Date Header
                        SizedBox(
                          width: 170,
                          child: Text(
                            'DATE',
                            style: AppTypography.label.copyWith(
                              color: AppColors.neutral10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),

                        // Actions Header
                        SizedBox(
                          width: 135,
                          child: Text(
                            'ACTIONS',
                            style: AppTypography.label.copyWith(
                              color: AppColors.neutral10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Table Rows List or Empty State
                  Expanded(
                    child: widget.clips.isEmpty
                        ? EmptyFeedView(controller: widget.controller)
                        : ListView.separated(
                            controller: _scrollController,
                      padding: EdgeInsets.zero,
                      itemCount:
                          widget.clips.length +
                          (widget.controller.loadingMore ? 1 : 0),
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        thickness: 1,
                        color: AppColors.neutral3,
                      ),
                      itemBuilder: (context, index) {
                        if (index >= widget.clips.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpacing.sm,
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.neutral8,
                                ),
                              ),
                            ),
                          );
                        }
                        final clip = widget.clips[index];
                        return ClipTableRow(
                          key: ValueKey(clip.id),
                          index: index + 1,
                          clip: clip,
                          controller: widget.controller,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ClipTableRow extends StatefulWidget {
  final int index;
  final ClipModel clip;
  final ClipboardController controller;

  const ClipTableRow({
    super.key,
    required this.index,
    required this.clip,
    required this.controller,
  });

  @override
  State<ClipTableRow> createState() => _ClipTableRowState();
}

class _ClipTableRowState extends State<ClipTableRow> {
  bool _hovered = false;

  bool get _isLengthy {
    final content = widget.clip.content;
    if (content.length > 50) return true;
    return content.contains('\n') || content.contains('\r');
  }

  void _copyToClipboard(BuildContext context) {
    if (widget.clip.isImage) {
      SystemActions.copyImageToClipboard(context, widget.clip.imagePath);
    } else {
      SystemActions.copyToClipboard(context, widget.clip.content);
    }
  }

  Future<void> _formatJson(BuildContext context) async {
    try {
      final decoded = jsonDecode(widget.clip.content.trim());
      const encoder = JsonEncoder.withIndent('    ');
      final formatted = encoder.convert(decoded);
      await widget.controller.updateClip(widget.clip.id, formatted);
      if (context.mounted) {
        AlertModal.show(
          context: context,
          title: 'Success',
          message: 'JSON formatted successfully.',
          type: AlertType.success,
          onConfirm: () {},
        );
      }
    } catch (_) {
      if (context.mounted) {
        AlertModal.show(
          context: context,
          title: 'Invalid JSON',
          message: 'Unable to parse valid JSON structure.',
          type: AlertType.error,
          onConfirm: () {},
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    final isSelected = widget.controller.selectedIds.contains(clip.id);
    final isSensitive = clip.isSensitive;
    final isMasked =
        isSensitive && !widget.controller.unmaskedIds.contains(clip.id);

    Color rowColor = AppColors.neutral0;
    if (isSelected) {
      rowColor = AppColors.primaryDark.withValues(alpha: 0.35);
    } else if (_hovered) {
      rowColor = AppColors.neutral2;
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        color: rowColor,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          children: [
            // Column 0: # Number
            SizedBox(
              width: 38,
              child: Text(
                '${widget.index}',
                style: AppTypography.caption.copyWith(
                  color: AppColors.neutral10,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),

            // Column 1: Select Checkbox
            SizedBox(
              width: 32,
              child: Center(
                child: AppCheckbox(
                  value: isSelected,
                  onChanged: (_) => widget.controller.toggleSelection(clip.id),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),

            // Column 2: Pin Action
            SizedBox(
              width: 32,
              child: Center(
                child: AppIconButton(
                  icon: clip.pinned
                      ? PhosphorIconsFill.pushPin
                      : PhosphorIconsBold.pushPin,
                  hoverIcon: clip.pinned
                      ? PhosphorIconsFill.pushPin
                      : PhosphorIconsDuotone.pushPin,
                  tooltip: clip.pinned ? 'Unpin clip' : 'Pin clip',
                  size: 18,
                  padding: const EdgeInsets.all(5),
                  borderRadius: 8,
                  iconColor: clip.pinned
                      ? AppColors.warningBase
                      : AppColors.neutral9,
                  hoverIconColor: clip.pinned
                      ? AppColors.warningBase
                      : AppColors.neutral12,
                  onTap: () async {
                    final willPin = !clip.pinned;
                    await widget.controller.togglePin(clip.id, clip.pinned);
                    if (context.mounted) {
                      AppToast.show(
                        context: context,
                        title: willPin ? 'Pinned' : 'Unpinned',
                        message: willPin
                            ? 'Clip pinned to top.'
                            : 'Clip unpinned.',
                        type: AlertType.pin,
                      );
                    }
                  },
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),

            // Column 3: Save Action
            SizedBox(
              width: 32,
              child: Center(
                child: AppIconButton(
                  icon: clip.saved
                      ? PhosphorIconsFill.bookmarkSimple
                      : PhosphorIconsBold.bookmarkSimple,
                  hoverIcon: clip.saved
                      ? PhosphorIconsFill.bookmarkSimple
                      : PhosphorIconsDuotone.bookmarkSimple,
                  tooltip: clip.saved ? 'Unsave clip' : 'Save clip',
                  size: 18,
                  padding: const EdgeInsets.all(5),
                  borderRadius: 8,
                  iconColor: clip.saved
                      ? AppColors.successBase
                      : AppColors.neutral9,
                  hoverIconColor: clip.saved
                      ? AppColors.successBase
                      : AppColors.neutral12,
                  onTap: () async {
                    final willSave = !clip.saved;
                    await widget.controller.toggleSave(clip.id, clip.saved);
                    if (context.mounted) {
                      AppToast.show(
                        context: context,
                        title: willSave ? 'Saved' : 'Unsaved',
                        message: willSave
                            ? 'Clip added to saved.'
                            : 'Clip removed from saved.',
                        type: AlertType.success,
                      );
                    }
                  },
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),

            // Column 4: Content Data Cell (Clickable for Modal on lengthy/all data)
            Expanded(
              child: InkWell(
                onTap: () => ClipDetailModal.show(
                  context: context,
                  clip: clip,
                  controller: widget.controller,
                ),
                borderRadius: BorderRadius.circular(8),
                hoverColor: AppColors.neutral4.withValues(alpha: 0.5),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: _buildContentCell(clip, isMasked),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),

            // Column 5: Tags
            SizedBox(width: 110, child: _buildTagsCell(clip)),
            const SizedBox(width: AppSpacing.sm),

            // Column 6: Date
            SizedBox(
              width: 170,
              child: Text(
                DateFormatter.format(clip.createdAt),
                style: AppTypography.label.copyWith(color: AppColors.neutral10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),

            // Column 7: Actions Column
            SizedBox(
              width: 135,
              child: _buildActionsRow(context, clip, isMasked, isSensitive),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentCell(ClipModel clip, bool isMasked) {
    if (clip.isImage) {
      final fileName = clip.imagePath.split(RegExp(r'[\\/]')).last;
      return Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.neutral3,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.neutral5),
            ),
            child: const Icon(
              PhosphorIconsRegular.image,
              size: 16,
              color: AppColors.primary300,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              fileName,
              style: AppTypography.caption.copyWith(color: AppColors.neutral12),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          const SizedBox(width: 6),
          AppTooltip(
            text: 'Expand full clip modal',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.neutral3,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(
                  PhosphorIconsFill.arrowsOutSimple,
                  size: 18,
                  color: AppColors.neutral10,
                ),
              ),
            ),
          ),
        ],
      );
    }

    final rawContent = clip.content;
    final previewSample = rawContent.length > 300
        ? rawContent.substring(0, 300)
        : rawContent;
    final displayString = isMasked
        ? '••••••••••••••••••••'
        : previewSample.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

    return Row(
      children: [
        // Content preview text with ellipsis
        Expanded(
          child: Text(
            displayString,
            style: AppTypography.body.copyWith(
              color: isMasked
                  ? AppColors.neutral8
                  : AppColors.neutral12.withValues(alpha: 0.75),
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),

        // If lengthy: show expand icon with tooltip
        if (_isLengthy || clip.isCode || clip.isJson) ...[
          const SizedBox(width: 6),
          AppTooltip(
            text: 'Expand full clip modal',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.neutral3,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(
                  PhosphorIconsFill.arrowsOutSimple,
                  size: 18,
                  color: AppColors.neutral10,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTagsCell(ClipModel clip) {
    if (clip.tagList.isEmpty) {
      return Text(
        '—',
        style: AppTypography.caption.copyWith(color: AppColors.neutral7),
      );
    }

    final tags = clip.tagList;
    final firstTag = tags.first;
    final remainingTags = tags.skip(1).toList();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            firstTag,
            style: AppTypography.caption.copyWith(
              color: AppColors.neutral11,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
        if (remainingTags.isNotEmpty) ...[
          const SizedBox(width: 4),
          AppTooltip(
            text: remainingTags.join(', '),
            child: Text(
              '+${remainingTags.length}',
              style: AppTypography.caption.copyWith(
                color: AppColors.neutral10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActionsRow(
    BuildContext context,
    ClipModel clip,
    bool isMasked,
    bool isSensitive,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        // Copy Action
        AppIconButton(
          icon: PhosphorIconsBold.copy,
          hoverIcon: PhosphorIconsDuotone.copy,
          tooltip: 'Copy content',
          size: 17,
          padding: const EdgeInsets.all(4),
          onTap: () => _copyToClipboard(context),
        ),
        const SizedBox(width: 4),

        // Edit Action (Modal)
        if (!clip.isImage) ...[
          AppIconButton(
            icon: PhosphorIconsBold.pencilSimple,
            hoverIcon: PhosphorIconsDuotone.pencilSimple,
            tooltip: 'Edit clip',
            size: 17,
            padding: const EdgeInsets.all(4),
            onTap: () => ClipEditModal.show(
              context: context,
              clip: clip,
              controller: widget.controller,
            ),
          ),
          const SizedBox(width: 4),
        ],

        // Contextual action
        if (clip.isUrl) ...[
          AppIconButton(
            icon: PhosphorIconsBold.arrowSquareOut,
            hoverIcon: PhosphorIconsDuotone.arrowSquareOut,
            tooltip: 'Open Link',
            size: 17,
            padding: const EdgeInsets.all(4),
            onTap: () => SystemActions.openUrl(context, clip.content),
          ),
          const SizedBox(width: 4),
        ] else if (clip.isFilePath || clip.isImage) ...[
          AppIconButton(
            icon: PhosphorIconsBold.folderOpen,
            hoverIcon: PhosphorIconsDuotone.folderOpen,
            tooltip: 'Reveal in Explorer',
            size: 17,
            padding: const EdgeInsets.all(4),
            onTap: () => SystemActions.revealInExplorer(
              context,
              clip.isImage ? clip.imagePath : clip.content,
            ),
          ),
          const SizedBox(width: 4),
        ] else if (clip.isJson) ...[
          AppIconButton(
            icon: PhosphorIconsBold.bracketsCurly,
            hoverIcon: PhosphorIconsDuotone.bracketsCurly,
            tooltip: 'Format JSON',
            size: 17,
            padding: const EdgeInsets.all(4),
            onTap: () => _formatJson(context),
          ),
          const SizedBox(width: 4),
        ],

        // Sensitive toggle mask action
        if (isSensitive) ...[
          AppIconButton(
            icon: isMasked
                ? PhosphorIconsBold.eye
                : PhosphorIconsBold.eyeSlash,
            hoverIcon: isMasked
                ? PhosphorIconsDuotone.eye
                : PhosphorIconsDuotone.eyeSlash,
            tooltip: isMasked ? 'Reveal' : 'Mask',
            size: 17,
            padding: const EdgeInsets.all(4),
            onTap: () => widget.controller.toggleMask(clip.id),
          ),
          const SizedBox(width: 4),
        ],

        // Delete Action
        AppIconButton(
          icon: PhosphorIconsBold.trash,
          hoverIcon: PhosphorIconsDuotone.trash,
          tooltip: 'Delete clip',
          size: 17,
          padding: const EdgeInsets.all(4),
          hoverColor: AppColors.errorBase.withValues(alpha: 0.15),
          iconColor: AppColors.neutral9,
          hoverIconColor: AppColors.errorBase,
          onTap: () {
            AlertModal.show(
              context: context,
              title: 'Delete Clip',
              message: 'Are you sure you want to delete this clip?',
              type: AlertType.error,
              confirmLabel: 'Delete',
              cancelLabel: 'Cancel',
              onConfirm: () async {
                await widget.controller.deleteClip(clip.id);
                AppToast.show(
                  title: 'Deleted',
                  message: 'Clip deleted successfully.',
                  type: AlertType.error,
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _HeaderFilterIcon extends StatefulWidget {
  final bool isActive;
  final IconData activeIcon;
  final IconData inactiveIcon;
  final Color activeColor;
  final String activeTooltip;
  final String inactiveTooltip;
  final VoidCallback onTap;

  const _HeaderFilterIcon({
    required this.isActive,
    required this.activeIcon,
    required this.inactiveIcon,
    required this.activeColor,
    required this.activeTooltip,
    required this.inactiveTooltip,
    required this.onTap,
  });

  @override
  State<_HeaderFilterIcon> createState() => _HeaderFilterIconState();
}

class _HeaderFilterIconState extends State<_HeaderFilterIcon> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    Color iconColor;
    if (widget.isActive) {
      iconColor = widget.activeColor;
    } else if (_hovered) {
      iconColor = AppColors.neutral12;
    } else {
      iconColor = AppColors.neutral9;
    }

    return AppTooltip(
      text: widget.isActive ? widget.activeTooltip : widget.inactiveTooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.isActive
                  ? widget.activeColor.withValues(alpha: 0.15)
                  : (_hovered ? AppColors.neutral3 : Colors.transparent),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              widget.isActive ? widget.activeIcon : widget.inactiveIcon,
              size: 18,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }
}
