import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class TagFilterItem extends StatefulWidget {
  final String label;
  final Object icon;
  final Object? activeIcon;
  final int count;
  final bool isActive;
  final VoidCallback onTap;
  final String? tooltipText;

  const TagFilterItem({
    super.key,
    required this.label,
    required this.icon,
    this.activeIcon,
    required this.count,
    required this.isActive,
    required this.onTap,
    this.tooltipText,
  });

  @override
  State<TagFilterItem> createState() => _TagFilterItemState();
}

class _TagFilterItemState extends State<TagFilterItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    Color fgColor = AppColors.neutral11;
    Color countBg = AppColors.neutral4;
    Color countFg = AppColors.neutral11;

    if (widget.isActive) {
      fgColor = _hovered ? AppColors.neutral13 : AppColors.neutral12;
      countBg = AppColors.neutral0;
      countFg = AppColors.neutral12;
    } else if (_hovered) {
      fgColor = AppColors.neutral13;
      countBg = AppColors.neutral5;
      countFg = AppColors.neutral12;
    }

    final currentIcon = (widget.isActive && widget.activeIcon != null)
        ? widget.activeIcon!
        : widget.icon;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(8),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
          child: Row(
            children: [
              PhosphorIcon(currentIcon, size: 16, color: fgColor),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  widget.label,
                  style: AppTypography.body.copyWith(
                    color: fgColor,
                    fontWeight: widget.isActive
                        ? FontWeight.w600
                        : FontWeight.w500,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: countBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${widget.count}',
                  style: AppTypography.tagline.copyWith(
                    color: countFg,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
