import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../models/clip_model.dart';
import '../../services/content_detector_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../../utils/date_formatter.dart';
import '../../utils/system_actions.dart';
import '../../utils/tag_icons.dart';
import '../common/alert_modal.dart';
import '../common/app_button.dart';
import '../common/app_dialog.dart';
import '../common/app_icon_button.dart';
import '../common/app_toast.dart';
import '../common/app_tooltip.dart';
import '../common/code_highlight_view.dart';
import '../common/tag_chip.dart';
import 'clip_edit_modal.dart';

class ClipDetailModal extends StatefulWidget {
  final ClipModel clip;
  final ClipboardController controller;

  const ClipDetailModal({
    super.key,
    required this.clip,
    required this.controller,
  });

  static Future<void> show({
    required BuildContext context,
    required ClipModel clip,
    required ClipboardController controller,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => ClipDetailModal(clip: clip, controller: controller),
    );
  }

  @override
  State<ClipDetailModal> createState() => _ClipDetailModalState();
}

class _ClipDetailModalState extends State<ClipDetailModal> {
  late bool _isMasked;
  late String _selectedLanguage;
  late bool _isCodeView;
  late String _currentContent;
  late List<String> _tags;
  bool _isPrettified = false;

  static const Map<String, String> _languageNames = {
    'auto': 'Code',
    'json': 'JSON',
    'dart': 'Dart',
    'rust': 'Rust',
    'javascript': 'JavaScript',
    'typescript': 'TypeScript',
    'python': 'Python',
    'sql': 'SQL',
    'xml': 'HTML / XML',
    'css': 'CSS',
    'bash': 'Bash',
    'yaml': 'YAML',
    'markdown': 'Markdown',
    'plaintext': 'Plain Text',
  };

  @override
  void initState() {
    super.initState();
    _isMasked =
        widget.clip.isSensitive &&
        !widget.controller.unmaskedIds.contains(widget.clip.id);
    final rawDetected = ContentDetectorService.detectLanguage(widget.clip.content);
    final detected = rawDetected != 'plaintext' ? rawDetected : widget.clip.detectedLanguage;
    if (widget.clip.isJson || detected == 'json') {
      _selectedLanguage = 'json';
    } else if (detected.isNotEmpty && detected != 'plaintext') {
      _selectedLanguage = detected;
    } else {
      _selectedLanguage = 'auto';
    }
    final isMarkdown = detected == 'markdown';
    _isCodeView =
        !isMarkdown &&
        (widget.clip.isCode ||
            widget.clip.isJson ||
            (_selectedLanguage != 'auto' && detected != 'plaintext') ||
            ContentDetectorService.isCode(widget.clip.content));
    _currentContent = widget.clip.content;
    _tags = List<String>.from(widget.clip.tagList);

    // Auto-prettify JSON if single-line
    if ((_selectedLanguage == 'json' || widget.clip.isJson) &&
        !_currentContent.contains('\n')) {
      final formatted = ContentDetectorService.formatJson(_currentContent);
      if (formatted != null) {
        _currentContent = formatted;
        _isPrettified = true;
      }
    }
  }

  bool _canPrettify() {
    return _selectedLanguage == 'json' ||
        widget.clip.isJson ||
        ContentDetectorService.isJson(widget.clip.content);
  }

  void _togglePrettify() {
    setState(() {
      if (_isPrettified) {
        _currentContent = widget.clip.content;
        _isPrettified = false;
      } else {
        final formatted = ContentDetectorService.formatJson(
          widget.clip.content,
        );
        if (formatted != null) {
          _currentContent = formatted;
          _isPrettified = true;
        }
      }
    });
  }

  String get _codeTabLabel {
    if (_selectedLanguage == 'auto') return 'Code';
    return _languageNames[_selectedLanguage] ?? _selectedLanguage.toUpperCase();
  }

  Future<void> _removeTag(String tag) async {
    setState(() {
      _tags.remove(tag);
    });
    await widget.controller.setClipTags(widget.clip.id, _tags);
  }

  Future<void> _addTag(String tag) async {
    if (_tags.contains(tag)) return;
    setState(() {
      _tags.add(tag);
    });
    await widget.controller.setClipTags(widget.clip.id, _tags);
  }

  Future<void> _copyContent() async {
    final cleanContent = widget.clip.content.startsWith('[FILE]:')
        ? widget.clip.content.substring(7)
        : _currentContent;

    await SystemActions.copyToClipboard(context, cleanContent);
  }

  Future<void> _copyPath() async {
    final path = widget.clip.isImage
        ? widget.clip.imagePath
        : widget.clip.content;
    await SystemActions.copyToClipboard(
      context,
      path,
      title: 'Path Copied',
      message: 'File path copied to clipboard.',
    );
  }

  Future<void> _copyImage() async {
    await SystemActions.copyImageToClipboard(context, widget.clip.imagePath);
  }

  bool _canOpenInExplorer(String content) {
    final trimmedContent = content.trim();
    return Platform.isWindows &&
        _tags.any((tag) => tag.toLowerCase() == 'paths') &&
        trimmedContent.isNotEmpty &&
        !trimmedContent.contains('\n') &&
        !trimmedContent.contains('\r');
  }

  bool _canOpenLink(String content) {
    final trimmedContent = content.trim();
    return trimmedContent.isNotEmpty &&
        !trimmedContent.contains('\n') &&
        !trimmedContent.contains('\r') &&
        (_tags.any((tag) => tag.toLowerCase() == 'links') ||
            widget.clip.isUrl);
  }

  void _showExplorerError(String message) {
    AppToast.show(
      context: context,
      message: message,
      type: AlertType.error,
    );
  }

  Future<void> _openInExplorer() async {
    var path = widget.clip.content.trim();
    if (path.length >= 2 &&
        ((path.startsWith('"') && path.endsWith('"')) ||
            (path.startsWith("'") && path.endsWith("'")))) {
      path = path.substring(1, path.length - 1);
    }
    path = path.replaceAll('/', r'\');
    if (path.isEmpty) {
      _showExplorerError('Path not found');
      return;
    }

    try {
      final entityType = FileSystemEntity.typeSync(path);
      final arguments = switch (entityType) {
        FileSystemEntityType.directory => [path],
        FileSystemEntityType.file => ['/select,$path'],
        _ => null,
      };
      if (arguments == null) {
        _showExplorerError('Path not found');
        return;
      }

      await Process.start(
        'explorer.exe',
        arguments,
        mode: ProcessStartMode.detached,
        runInShell: false,
      );
    } on FileSystemException {
      _showExplorerError('Path not found');
    } on ArgumentError {
      _showExplorerError('Path not found');
    } on ProcessException {
      _showExplorerError('Failed to open in Explorer');
    }
  }

  String _formatLanguageHeader() {
    if (widget.clip.isImage) return 'Image Clip';
    if (!_isCodeView) return 'Text Entry';
    final name =
        _languageNames[_selectedLanguage] ?? _selectedLanguage.toUpperCase();
    return '$name Snippet';
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    final isImage = clip.isImage;
    final isSensitive = clip.isSensitive;
    final canOpenInExplorer = _canOpenInExplorer(clip.content);

    final displayText = isImage
        ? clip.imagePath
        : (_isMasked
              ? '•' * (clip.content.length.clamp(12, 32))
              : _currentContent);

    return AppDialog(
      width: 820,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      borderRadius: 32,
      borderWidth: 1.5,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Modal Header
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.neutral3, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      _formatLanguageHeader(),
                      style: AppTypography.subtitle.copyWith(
                        color: AppColors.neutral12,
                      ),
                    ),
                    const Spacer(),
                    AppIconButton(
                      icon: PhosphorIconsBold.x,
                      tooltip: 'Close',
                      iconColor: AppColors.neutral10,
                      hoverColor: AppColors.neutral4,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ..._tags.map(
                      (tag) =>
                          TagChip(tag: tag, onDelete: () => _removeTag(tag)),
                    ),
                    _AddTagButton(
                      unassignedTags: AppConstants.availableTags
                          .where((t) => !_tags.contains(t))
                          .toList(),
                      onTagSelected: _addTag,
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Modal Body
          Flexible(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: isImage
                  ? Center(
                      child: SingleChildScrollView(
                        child: _buildImagePreview(clip.imagePath),
                      ),
                    )
                  : (_isMasked
                        ? _buildMaskedBlock(displayText)
                        : (_isCodeView
                              ? _buildCodeBlock(
                                  _currentContent,
                                  _selectedLanguage,
                                )
                              : _buildTextBlock(_currentContent))),
            ),
          ),

          // Modal Stats & Actions Footer
          AppDialogFooter(
            child: Row(
              children: [
                Text(
                  DateFormatter.format(clip.createdAt),
                  style: AppTypography.caption.copyWith(
                    color: AppColors.neutral9,
                  ),
                ),
                const Spacer(),
                // Sensitive mask toggle
                if (isSensitive) ...[
                  AppButton(
                    variant: ButtonVariant.outline,
                    size: ButtonSize.sm,
                    onClick: () {
                      setState(() {
                        _isMasked = !_isMasked;
                      });
                      widget.controller.toggleMask(clip.id);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isMasked
                              ? PhosphorIconsRegular.eye
                              : PhosphorIconsRegular.eyeSlash,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(_isMasked ? 'Reveal' : 'Mask'),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                // Edit Button
                if (!isImage) ...[
                  _ModalFooterActionButton(
                    label: 'Edit',
                    onClick: () {
                      Navigator.of(context).pop();
                      ClipEditModal.show(
                        context: context,
                        clip: clip,
                        controller: widget.controller,
                      );
                    },
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                if (canOpenInExplorer) ...[
                  _ModalFooterActionButton(
                    label: 'Open in Explorer',
                    onClick: _openInExplorer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                if (_canOpenLink(clip.content)) ...[
                  _ModalFooterActionButton(
                    label: 'Open Link',
                    onClick: () =>
                        SystemActions.openUrl(context, clip.content),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                // Action Buttons: Copy Path / Copy Image for Images, or standard Copy for other types
                if (isImage) ...[
                  AppButton(
                    variant: ButtonVariant.outline,
                    size: ButtonSize.sm,
                    onClick: _copyPath,
                    child: const Text('Copy Path'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppButton(
                    variant: ButtonVariant.primary,
                    size: ButtonSize.sm,
                    onClick: _copyImage,
                    child: const Text('Copy Image'),
                  ),
                ] else ...[
                  AppButton(
                    variant: ButtonVariant.primary,
                    size: ButtonSize.sm,
                    onClick: _copyContent,
                    child: const Text('Copy'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageTabs() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModalTabItem(
            label: _codeTabLabel,
            tooltip: 'View as $_codeTabLabel',
            isSelected: _isCodeView,
            onTap: () {
              if (!_isCodeView) {
                setState(() => _isCodeView = true);
              }
            },
          ),
          _ModalTabItem(
            label: 'Plain Text',
            tooltip: 'View as plain text',
            isSelected: !_isCodeView,
            onTap: () {
              if (_isCodeView) {
                setState(() => _isCodeView = false);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPrettifyButton() {
    return AppTooltip(
      text: _isPrettified ? 'Revert to Raw Text' : 'Format / Prettify Content',
      child: InkWell(
        onTap: _togglePrettify,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _isPrettified ? AppColors.primaryDark : AppColors.neutral3,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _isPrettified ? AppColors.primaryBase : AppColors.neutral5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                PhosphorIconsRegular.magicWand,
                size: 13,
                color: _isPrettified
                    ? AppColors.primaryBase
                    : AppColors.neutral11,
              ),
              const SizedBox(width: 5),
              Text(
                _isPrettified ? 'Formatted' : 'Prettify',
                style: AppTypography.caption.copyWith(
                  color: _isPrettified
                      ? AppColors.primaryBase
                      : AppColors.neutral12,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImagePreview(String imagePath) {
    final file = File(imagePath);
    if (!file.existsSync()) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        alignment: Alignment.center,
        child: Text(
          'Image file not found at: $imagePath',
          style: AppTypography.body.copyWith(color: AppColors.errorBase),
        ),
      );
    }
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxHeight: 460),
        decoration: const ShapeDecoration(
          color: AppColors.neutral0,
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
          ),
        ),
        foregroundDecoration: const ShapeDecoration(
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
            side: BorderSide(color: AppColors.neutral0, width: 2),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ClipPath(
          clipper: const SquircleClipper(radius: 24),
          child: Image.file(file, fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _buildCodeBlock(String code, String language) {
    final lines = code.split('\n');
    final lineCount = lines.length;
    final wordCount = code.trim().isEmpty
        ? 0
        : code.trim().split(RegExp(r'\s+')).length;

    return CodeHighlightView(
      code: code,
      language: language,
      header: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 8,
        ),
        decoration: const BoxDecoration(
          color: AppColors.neutral2,
          border: Border(
            bottom: BorderSide(color: AppColors.neutral3, width: 1),
          ),
        ),
        child: Row(
          children: [
            _buildLanguageTabs(),
            if (_canPrettify()) ...[
              const SizedBox(width: AppSpacing.sm),
              _buildPrettifyButton(),
            ],
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '$wordCount words  •  $lineCount lines  •  ${code.length} chars',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label.copyWith(color: AppColors.neutral10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMaskedBlock(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.neutral1,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral4),
      ),
      child: Center(
        child: Text(
          text,
          style: AppTypography.heading4.copyWith(
            color: AppColors.neutral8,
            letterSpacing: 4,
          ),
        ),
      ),
    );
  }

  Widget _buildTextBlock(String text) {
    final lineCount = text.split('\n').length;
    final wordCount = text.trim().isEmpty
        ? 0
        : text.trim().split(RegExp(r'\s+')).length;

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
            // Toolbar for text block to allow switching to code view
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 8,
              ),
              decoration: const BoxDecoration(
                color: AppColors.neutral2,
                border: Border(
                  bottom: BorderSide(color: AppColors.neutral3, width: 1),
                ),
              ),
              child: Row(
                children: [
                  _buildLanguageTabs(),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '$wordCount words  •  $lineCount lines  •  ${text.length} chars',
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.neutral9,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SelectionArea(
                  child: Text(
                    text,
                    style: AppTypography.body.copyWith(
                      color: AppColors.neutral12.withValues(alpha: 0.85),
                      height: 1.6,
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

class _ModalFooterActionButton extends StatelessWidget {
  final String label;
  final VoidCallback onClick;

  const _ModalFooterActionButton({
    required this.label,
    required this.onClick,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton(
      variant: ButtonVariant.outline,
      size: ButtonSize.sm,
      onClick: onClick,
      child: Text(label),
    );
  }
}

class _AddTagButton extends StatefulWidget {
  final List<String> unassignedTags;
  final ValueChanged<String> onTagSelected;

  const _AddTagButton({
    required this.unassignedTags,
    required this.onTagSelected,
  });

  @override
  State<_AddTagButton> createState() => _AddTagButtonState();
}

class _AddTagButtonState extends State<_AddTagButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Add tag',
      color: AppColors.neutral2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.neutral4),
      ),
      elevation: 8,
      constraints: const BoxConstraints(maxHeight: 280, maxWidth: 220),
      onSelected: widget.onTagSelected,
      itemBuilder: (ctx) {
        if (widget.unassignedTags.isEmpty) {
          return [
            PopupMenuItem<String>(
              enabled: false,
              child: Text(
                'All tags assigned',
                style: AppTypography.caption.copyWith(
                  color: AppColors.neutral8,
                ),
              ),
            ),
          ];
        }
        return widget.unassignedTags.map((tag) {
          return PopupMenuItem<String>(
            value: tag,
            height: 34,
            child: Row(
              children: [
                Icon(
                  TagIcons.getFillIcon(tag),
                  size: 15,
                  color: AppColors.neutral10,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tag,
                    style: AppTypography.body.copyWith(
                      color: AppColors.neutral12,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList();
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: _hovered ? AppColors.neutral3 : AppColors.neutral2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered ? AppColors.neutral6 : AppColors.neutral4,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                PhosphorIconsBold.plus,
                size: 12,
                color: _hovered ? AppColors.neutral12 : AppColors.neutral10,
              ),
              const SizedBox(width: 4),
              Text(
                'Add Tag',
                style: AppTypography.tagline.copyWith(
                  color: _hovered ? AppColors.neutral12 : AppColors.neutral10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModalTabItem extends StatefulWidget {
  final String label;
  final String tooltip;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModalTabItem({
    required this.label,
    required this.tooltip,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_ModalTabItem> createState() => _ModalTabItemState();
}

class _ModalTabItemState extends State<_ModalTabItem> {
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
