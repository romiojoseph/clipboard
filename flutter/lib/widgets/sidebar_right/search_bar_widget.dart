import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class SearchBarWidget extends StatefulWidget {
  final String query;
  final ValueChanged<String> onQueryChange;

  const SearchBarWidget({
    super.key,
    required this.query,
    required this.onQueryChange,
  });

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  Timer? _debounce;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
    _focusNode = FocusNode()..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant SearchBarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _controller.text && !_focusNode.hasFocus) {
      _controller.value = _controller.value.copyWith(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        widget.onQueryChange(value);
      }
    });
    setState(() {});
  }

  void _clear() {
    _controller.clear();
    _debounce?.cancel();
    widget.onQueryChange('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isFocused = _focusNode.hasFocus;

    Color bottomBorderColor = Colors.transparent;
    double bottomBorderWidth = 1.6;

    if (isFocused) {
      bottomBorderColor = AppColors.neutral8;
      bottomBorderWidth = 1.6;
    } else if (_hovered) {
      bottomBorderColor = AppColors.neutral6;
      bottomBorderWidth = 1.6;
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: bottomBorderColor,
              width: bottomBorderWidth,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              PhosphorIconsBold.magnifyingGlass,
              size: 15,
              color: isFocused
                  ? AppColors.neutral10
                  : (_hovered ? AppColors.neutral10 : AppColors.neutral8),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                onChanged: _onChanged,
                onSubmitted: (value) {
                  _debounce?.cancel();
                  widget.onQueryChange(value);
                },
                style: AppTypography.body.copyWith(
                  color: AppColors.neutral12,
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  hintText: 'Search clips...',
                  hintStyle: AppTypography.body.copyWith(
                    color: AppColors.neutral8,
                    fontSize: 13,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
            if (_controller.text.isNotEmpty)
              InkWell(
                onTap: _clear,
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    PhosphorIconsBold.x,
                    size: 12,
                    color: AppColors.neutral8,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
