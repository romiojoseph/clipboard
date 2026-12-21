import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../common/app_tooltip.dart';

class SortTabs extends StatelessWidget {
  final String currentSort;
  final ValueChanged<String> onSortChange;

  const SortTabs({
    super.key,
    required this.currentSort,
    required this.onSortChange,
  });

  static const List<({String key, String label, String tooltip})> sortOptions =
      [
        (key: 'recent', label: 'Recent', tooltip: 'Sort by newest first'),
        (key: 'oldest', label: 'Oldest', tooltip: 'Sort by oldest first'),
        (key: 'pinned', label: 'Pinned', tooltip: 'Sort by pinned clips first'),
        (key: 'saved', label: 'Saved', tooltip: 'Sort by saved clips first'),
      ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral4),
      ),
      child: Row(
        children: sortOptions.map((opt) {
          final isSelected = opt.key == currentSort;
          return Expanded(
            child: _SortTabItem(
              label: opt.label,
              tooltip: opt.tooltip,
              isSelected: isSelected,
              onTap: () => onSortChange(opt.key),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SortTabItem extends StatefulWidget {
  final String label;
  final String tooltip;
  final bool isSelected;
  final VoidCallback onTap;

  const _SortTabItem({
    required this.label,
    required this.tooltip,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SortTabItem> createState() => _SortTabItemState();
}

class _SortTabItemState extends State<_SortTabItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    Color bgColor = Colors.transparent;
    Color fgColor = AppColors.neutral10;

    if (widget.isSelected) {
      bgColor = AppColors.neutral4;
      fgColor = _hovered ? AppColors.neutral13 : AppColors.neutral12;
    } else if (_hovered) {
      bgColor = AppColors.neutral3;
      fgColor = AppColors.neutral12;
    }

    return AppTooltip(
      text: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              widget.label,
              style: AppTypography.tagline.copyWith(
                color: fgColor,
                fontWeight: widget.isSelected
                    ? FontWeight.w600
                    : FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
