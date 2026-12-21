import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class AppTooltip extends StatelessWidget {
  final String text;
  final Widget child;

  const AppTooltip({
    super.key,
    required this.text,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return child;
    return Tooltip(
      message: text,
      waitDuration: const Duration(milliseconds: 400),
      showDuration: const Duration(milliseconds: 2000),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.neutral2,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.neutral4),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      textStyle: AppTypography.caption.copyWith(color: AppColors.neutral12),
      child: child,
    );
  }
}
