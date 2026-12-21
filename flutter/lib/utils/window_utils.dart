import 'package:window_manager/window_manager.dart';

Window? currentWindow() {
  final manager = WindowManager.instance;
  final current = manager.getCurrent();
  if (current != null) return current;
  final windows = manager.getAll();
  return windows.isEmpty ? null : windows.first;
}
