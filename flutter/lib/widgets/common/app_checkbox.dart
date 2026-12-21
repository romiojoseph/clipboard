import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';

class AppCheckbox extends StatelessWidget {
  final bool? value; // null = indeterminate / partial
  final ValueChanged<bool?>? onChanged;

  const AppCheckbox({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final isChecked = value == true;
    final isIndeterminate = value == null;
    final isActive = isChecked || isIndeterminate;

    return InkWell(
      onTap: onChanged != null ? () => onChanged!(!isChecked) : null,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: isActive ? AppColors.primaryBase : Colors.transparent,
          border: Border.all(
            color: isActive ? AppColors.primaryBase : AppColors.neutral7,
            width: 1.5,
          ),
        ),
        child: isChecked
            ? const Icon(Icons.check, size: 12, color: AppColors.neutral13)
            : isIndeterminate
            ? const Icon(
                PhosphorIconsBold.minus,
                size: 12,
                color: AppColors.neutral13,
              )
            : null,
      ),
    );
  }
}
