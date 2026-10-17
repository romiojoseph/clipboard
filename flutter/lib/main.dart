import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'controllers/clipboard_controller.dart';
import 'theme/app_theme.dart';
import 'utils/constants.dart';
import 'widgets/common/app_toast.dart';
import 'widgets/main_layout.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows) {
    await windowManager.ensureInitialized();

    // Hide the window immediately so it never flashes at the small default size.
    await windowManager.setPreventClose(false);
    await windowManager.hide();

    const windowOptions = WindowOptions(
      size: Size(1280, 800),
      minimumSize: Size(960, 600),
      center: true,
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      title: AppConstants.appTitle,
      titleBarStyle: TitleBarStyle.hidden,
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      try {
        await windowManager.setIcon('assets/icon.ico');
      } catch (_) {}
    });

    // waitUntilReadyToShow fires before the Win32 window is fully composed.
    // A short delay lets the compositor settle so maximize() takes effect
    // on the first frame rather than snapping after a visible size flash.
    await Future.delayed(const Duration(milliseconds: 80));
    await windowManager.maximize();
    await windowManager.show();
    await windowManager.focus();
  }

  runApp(const ClipboardApp());
}

class ClipboardApp extends StatefulWidget {
  const ClipboardApp({super.key});

  @override
  State<ClipboardApp> createState() => _ClipboardAppState();
}

class _ClipboardAppState extends State<ClipboardApp> with WindowListener {
  late final ClipboardController _controller;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      windowManager.addListener(this);
    }
    _controller = ClipboardController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (Platform.isWindows) {
      windowManager.removeListener(this);
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  void onWindowClose() async {
    _controller.dispose();
    exit(0);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: AppToast.navigatorKey,
      title: AppConstants.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => MainLayout(controller: _controller),
      ),
    );
  }
}
