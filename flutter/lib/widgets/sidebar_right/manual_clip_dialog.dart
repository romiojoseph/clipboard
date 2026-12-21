import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/alert_modal.dart';
import '../common/app_button.dart';
import '../common/app_dialog.dart';
import '../common/app_tooltip.dart';

class ManualClipDialog extends StatefulWidget {
  final ClipboardController controller;

  const ManualClipDialog({super.key, required this.controller});

  static Future<void> show(
    BuildContext context,
    ClipboardController controller,
  ) {
    return showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => ManualClipDialog(controller: controller),
    );
  }

  @override
  State<ManualClipDialog> createState() => _ManualClipDialogState();
}

class _ManualClipDialogState extends State<ManualClipDialog> {
  final TextEditingController _textController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() => _loading = true);
    await widget.controller.addClip(text);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _importFiles() async {
    final pickedFiles = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'md'],
    );

    if (pickedFiles.isNotEmpty) {
      setState(() => _loading = true);
      final files = pickedFiles
          .map((pf) => pf.path)
          .whereType<String>()
          .map((p) => File(p))
          .toList();

      final count = await widget.controller.importFiles(files);
      if (mounted) {
        Navigator.of(context).pop();
        AlertModal.show(
          context: context,
          title: 'Import Complete',
          message: 'Successfully imported $count clip(s) from your file(s).',
          type: AlertType.success,
          onConfirm: () {},
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      width: 600,
      borderRadius: 32,
      borderWidth: 1.5,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDialogHeader(
            title: 'Add Clip Manually',
            titleStyle: AppTypography.heading6.copyWith(
              color: AppColors.neutral13,
            ),
            showDivider: true,
            padding: const EdgeInsets.all(AppSpacing.md),
            onClose: () => Navigator.of(context).pop(),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _textController,
                  maxLines: 8,
                  minLines: 5,
                  autofocus: true,
                  style: AppTypography.body.copyWith(
                    color: AppColors.neutral12,
                    height: 1.5,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Write here...',
                    hintStyle: AppTypography.body.copyWith(
                      color: AppColors.neutral8,
                    ),
                    filled: true,
                    fillColor: AppColors.neutral1,
                    contentPadding: const EdgeInsets.all(AppSpacing.md),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.neutral6),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.neutral6),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.neutral6,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        variant: ButtonVariant.primary,
                        size: ButtonSize.md,
                        disabled: _loading,
                        onClick: _add,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(PhosphorIconsFill.plusCircle, size: 24),
                            SizedBox(width: 6),
                            Text('Add Clip'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppTooltip(
                      text: 'Import Clips File (.txt, .md)',
                      child: AppButton(
                        variant: ButtonVariant.outline,
                        size: ButtonSize.md,
                        disabled: _loading,
                        onClick: _importFiles,
                        child: const Icon(
                          PhosphorIconsRegular.uploadSimple,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
