import 'package:material_ui/material_ui.dart';
import '../../controllers/clipboard_controller.dart';
import '../../models/clip_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../common/alert_modal.dart';
import '../common/app_button.dart';
import '../common/app_dialog.dart';

class ClipEditModal extends StatefulWidget {
  final ClipModel clip;
  final ClipboardController controller;

  const ClipEditModal({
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
      builder: (ctx) => ClipEditModal(clip: clip, controller: controller),
    );
  }

  @override
  State<ClipEditModal> createState() => _ClipEditModalState();
}

class _ClipEditModalState extends State<ClipEditModal> {
  late final TextEditingController _textController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.clip.content);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final newText = _textController.text.trim();
    if (newText.isEmpty) {
      AlertModal.show(
        context: context,
        title: 'Empty Content',
        message: 'Clip content cannot be empty.',
        type: AlertType.warning,
        onConfirm: () {},
      );
      return;
    }

    setState(() => _saving = true);
    await widget.controller.updateClip(widget.clip.id, newText);
    if (mounted) {
      Navigator.of(context).pop();
      AlertModal.show(
        context: context,
        title: 'Updated',
        message: 'Clip content updated successfully.',
        type: AlertType.info,
        onConfirm: () {},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      width: 700,
      borderRadius: 32,
      borderWidth: 1.5,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          AppDialogHeader(
            title: 'Edit Clip',
            titleStyle: AppTypography.heading6.copyWith(
              color: AppColors.neutral13,
            ),
            showDivider: true,
            padding: const EdgeInsets.all(AppSpacing.md),
            onClose: () => Navigator.of(context).pop(),
          ),

          // Content Editor
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: TextField(
              controller: _textController,
              maxLines: 12,
              minLines: 6,
              autofocus: true,
              style: AppTypography.body.copyWith(
                color: AppColors.neutral12,
                fontFamily: 'monospace',
                height: 1.5,
              ),
              decoration: InputDecoration(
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
          ),

          // Footer Actions
          AppDialogFooter(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AppButton(
                  variant: ButtonVariant.outline,
                  size: ButtonSize.sm,
                  onClick: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  variant: ButtonVariant.primary,
                  size: ButtonSize.sm,
                  disabled: _saving,
                  onClick: _handleSave,
                  child: Text(_saving ? 'Saving...' : 'Save Changes'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
