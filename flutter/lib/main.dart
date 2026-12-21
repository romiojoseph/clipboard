import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';
import 'controllers/clipboard_controller.dart';
import 'theme/app_theme.dart';
import 'utils/constants.dart';
import 'utils/window_utils.dart';
import 'widgets/common/app_toast.dart';
import 'widgets/main_layout.dart';

void _applyWindowDefaults(Window window) {
  window.titleBarStyle = TitleBarStyle.hidden;
  window.isWindowControlButtonsVisible = false;
  window.minimumSize = (const Size(960, 600)).toNative();
  window.setSize((const Size(1280, 800)).toNative(), false);
  window.center();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var configuredBeforeRunApp = false;
  if (Platform.isWindows) {
    final window = currentWindow();
    if (window != null) {
      _applyWindowDefaults(window);
      window.title = AppConstants.appTitle;
      configuredBeforeRunApp = true;
    }
  }

  runApp(const ClipboardApp());

  if (Platform.isWindows) {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    final window = currentWindow();
    if (window == null) return;
    if (!configuredBeforeRunApp) {
      _applyWindowDefaults(window);
      window.title = AppConstants.appTitle;
    }
    window.maximize();
    window.show();
    window.focus();
  }
}

class ClipboardApp extends StatefulWidget {
  const ClipboardApp({super.key});

  @override
  State<ClipboardApp> createState() => _ClipboardAppState();
}

class _ClipboardAppState extends State<ClipboardApp> {
  late final ClipboardController _controller;
  ListenerId? _windowListenerId;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      _windowListenerId = WindowManager.instance.addListener(_onWindowEvent);
    }
    _controller = ClipboardController();
    _controller.initialize();
  }

  @override
  void dispose() {
    final listenerId = _windowListenerId;
    if (listenerId != null) {
      WindowManager.instance.removeListener(listenerId);
    }
    _controller.dispose();
    super.dispose();
  }

  void _onWindowEvent(WindowEvent event) {
    if (event is WindowCloseRequestedEvent) {
      _controller.dispose();
      exit(0);
    }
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
