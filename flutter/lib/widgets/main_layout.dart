import 'package:material_ui/material_ui.dart';
import '../../controllers/clipboard_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'center_feed/clip_table.dart';
import 'common/app_title_bar.dart';
import 'sidebar_left/left_panel.dart';
import 'sidebar_right/right_panel.dart';

class MainLayout extends StatelessWidget {
  final ClipboardController controller;

  const MainLayout({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final visibleClips = controller.filteredAndSortedClips;

    return Scaffold(
      backgroundColor: AppColors.neutral0,
      body: Column(
            children: [
              AppTitleBar(controller: controller),
              Expanded(
                child: Row(
                  children: [
                    // Left Sidebar: Tags
                    LeftPanel(controller: controller),

              // Center Area: Clips Feed Table
              Expanded(
                child: ColoredBox(
                  color: AppColors.neutral0,
                  child: Column(
                    children: [
                      if (controller.error != null)
                        Container(
                          width: double.infinity,
                          padding: AppSpacing.paddingMd,
                          margin: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.errorDark,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.errorBase),
                          ),
                          child: Text(
                            controller.error!,
                            style: const TextStyle(color: AppColors.errorLight),
                            textAlign: TextAlign.center,
                          ),
                        ),

                      // Feed content table
                      Expanded(
                        child: ClipTable(
                          clips: visibleClips,
                          controller: controller,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Right Sidebar: Controls & Actions
              RightPanel(controller: controller),
            ],
          ),
        ),
      ],
    ),
  );
  }
}
