import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import 'app_tooltip.dart';

class AppIconButton extends StatefulWidget {
  final Object icon;
  final Object? hoverIcon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final Color? iconColor;
  final Color? hoverIconColor;
  final Color? hoverColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const AppIconButton({
    super.key,
    required this.icon,
    this.hoverIcon,
    required this.onTap,
    this.tooltip,
    this.size = 15,
    this.iconColor,
    this.hoverIconColor,
    this.hoverColor,
    this.padding = const EdgeInsets.all(5),
    this.borderRadius = 6,
  });

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final currentColor = _hovered
        ? (widget.hoverIconColor ?? AppColors.neutral12)
        : (widget.iconColor ?? AppColors.neutral9);

    final currentIcon = (_hovered && widget.hoverIcon != null)
        ? widget.hoverIcon!
        : widget.icon;

    Widget button = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: _hovered
            ? (widget.hoverColor ?? AppColors.neutral4)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        hoverColor: Colors.transparent,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        mouseCursor: SystemMouseCursors.click,
        child: Padding(
          padding: widget.padding,
          child: PhosphorIcon(
            currentIcon,
            size: widget.size,
            color: currentColor,
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      button = AppTooltip(
        text: widget.tooltip!,
        child: button,
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: button,
    );
  }
}
