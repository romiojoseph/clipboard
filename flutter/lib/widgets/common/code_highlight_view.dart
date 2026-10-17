import 'package:flutter/material.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

const Map<String, TextStyle> codeHighlightDarkTheme = {
  'root': TextStyle(
    backgroundColor: AppColors.neutral1,
    color: AppColors.neutral12,
  ),
  'keyword': TextStyle(color: Color(0xFFFF7B72), fontWeight: FontWeight.w500),
  'built_in': TextStyle(color: Color(0xFF79C0FF)),
  'type': TextStyle(color: Color(0xFFFFA657)),
  'literal': TextStyle(color: Color(0xFF79C0FF)),
  'number': TextStyle(color: Color(0xFF79C0FF)),
  'string': TextStyle(color: Color(0xFFA5D6FF)),
  'comment': TextStyle(color: Color(0xFF8B949E), fontStyle: FontStyle.italic),
  'doctag': TextStyle(color: Color(0xFFFF7B72)),
  'title': TextStyle(color: Color(0xFFD2A8FF), fontWeight: FontWeight.w500),
  'function': TextStyle(color: Color(0xFFD2A8FF)),
  'attr': TextStyle(color: Color(0xFF79C0FF)),
  'variable': TextStyle(color: Color(0xFFFFA657)),
  'tag': TextStyle(color: Color(0xFF7EE787)),
  'name': TextStyle(color: Color(0xFF7EE787)),
  'selector-tag': TextStyle(color: Color(0xFFFF7B72)),
  'selector-class': TextStyle(color: Color(0xFF79C0FF)),
  'selector-id': TextStyle(color: Color(0xFFD2A8FF)),
  'selector-attr': TextStyle(color: Color(0xFF79C0FF)),
  'attribute': TextStyle(color: Color(0xFF79C0FF)),
  'meta': TextStyle(color: Color(0xFF8B949E)),
  'params': TextStyle(color: Color(0xFFFFA657)),
  'punctuation': TextStyle(color: Color(0xFF8B949E)),
  'operator': TextStyle(color: Color(0xFFFF7B72)),
  'bullet': TextStyle(color: Color(0xFF79C0FF)),
  'link': TextStyle(
    color: Color(0xFFA5D6FF),
    decoration: TextDecoration.underline,
  ),
  'quote': TextStyle(color: Color(0xFF8B949E), fontStyle: FontStyle.italic),
  'section': TextStyle(color: Color(0xFFD2A8FF), fontWeight: FontWeight.w500),
  'symbol': TextStyle(color: Color(0xFF79C0FF)),
  'addition': TextStyle(
    color: Color(0xFF7EE787),
    backgroundColor: Color(0x1F2EA043),
  ),
  'deletion': TextStyle(
    color: Color(0xFFFFA198),
    backgroundColor: Color(0x1FFA5656),
  ),
};

class SquircleClipper extends CustomClipper<Path> {
  final double radius;
  const SquircleClipper({this.radius = 32});

  @override
  Path getClip(Size size) {
    return ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    ).getOuterPath(Offset.zero & size);
  }

  @override
  bool shouldReclip(SquircleClipper oldClipper) => oldClipper.radius != radius;
}

class CodeHighlightView extends StatelessWidget {
  final String code;
  final String language;
  final Widget? header;
  final Map<String, TextStyle> theme;

  const CodeHighlightView({
    super.key,
    required this.code,
    required this.language,
    this.header,
    this.theme = codeHighlightDarkTheme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const ShapeDecoration(
        color: AppColors.neutral1,
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(32)),
        ),
      ),
      foregroundDecoration: const ShapeDecoration(
        shape: ContinuousRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(32)),
          side: BorderSide(color: AppColors.neutral0, width: 2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipPath(
        clipper: const SquircleClipper(radius: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?header,

            // Code Body with SelectionArea
            Flexible(
              child: SelectionArea(
                child: SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: HighlightView(
                      code,
                      language: language == 'plaintext' ? '' : language,
                      theme: theme,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      textStyle: const TextStyle(
                        fontSize: AppTypography.bodySize,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
