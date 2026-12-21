import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/tag_icons.dart';
import 'app_tooltip.dart';

class TagChip extends StatelessWidget {
  final String tag;
  final bool compact;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const TagChip({
    super.key,
    required this.tag,
    this.compact = false,
    this.margin,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final padding = compact
        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 2)
        : const EdgeInsets.symmetric(horizontal: 8, vertical: 3);
    final borderRadius = compact ? 12.0 : 16.0;
    final iconSize = compact ? 14.0 : 16.0;
    final fontSize = compact ? 13.0 : null;
    final spacing = compact ? 3.0 : 4.0;

    Widget content = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.neutral2,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.neutral4, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            TagIcons.getFillIcon(tag),
            size: iconSize,
            color: AppColors.neutral10,
          ),
          SizedBox(width: spacing),
          Flexible(
            child: Text(
              tag,
              style: AppTypography.tagline.copyWith(
                color: AppColors.neutral11,
                fontSize: fontSize,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          if (onDelete != null) ...[
            const SizedBox(width: 7),
            AppTooltip(
              text: 'Remove $tag',
              child: _ChipDeleteButton(onDelete: onDelete!),
            ),
          ],
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      );
    }

    return content;
  }
}

class _ChipDeleteButton extends StatefulWidget {
  final VoidCallback onDelete;

  const _ChipDeleteButton({required this.onDelete});

  @override
  State<_ChipDeleteButton> createState() => _ChipDeleteButtonState();
}

class _ChipDeleteButtonState extends State<_ChipDeleteButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onDelete,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Icon(
            PhosphorIconsBold.x,
            size: 12,
            color: _hovered ? AppColors.neutral12 : AppColors.neutral10,
          ),
        ),
      ),
    );
  }
}
