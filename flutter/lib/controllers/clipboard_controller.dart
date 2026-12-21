import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/clip_model.dart';
import '../services/daemon_service.dart';
import '../services/database_service.dart';

enum BulkTagState { none, some, all }

class ClipboardController extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;

  List<ClipModel> _clips = [];
  int _totalCount = 0;
  int _allClipsCount = 0;
  final int _pageSize = 50;

  String _query = '';
  String? _selectedTagFilter;
  String _sortBy = 'recent';
  bool _filterPinned = false;
  bool _filterSaved = false;
  bool _recording = true;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  final Set<int> _selectedIds = {};
  final Set<int> _unmaskedIds = {};
  int? _editingId;
  String _editText = '';

  Timer? _dbPollTimer;
  Timer? _searchDebounce;
  int _consecutiveNoChanges = 0;
  (int, String)? _lastDbSignature;
  Map<String, int> _tagCounts = {};

  List<ClipModel> get clips => _clips;
  int get totalCount => _totalCount;
  int get allClipsCount => _allClipsCount;
  int get pageSize => _pageSize;
  bool get hasMore => _hasMore;
  bool get loadingMore => _loadingMore;
  String get query => _query;
  String? get selectedTagFilter => _selectedTagFilter;
  String get sortBy => _sortBy;
  bool get filterPinned => _filterPinned;
  bool get filterSaved => _filterSaved;
  bool get recording => _recording;
  bool get loading => _loading;
  String? get error => _error;
  Set<int> get selectedIds => _selectedIds;
  Set<int> get unmaskedIds => _unmaskedIds;
  int? get editingId => _editingId;
  String get editText => _editText;
  Map<String, int> get tagCounts => _tagCounts;

  bool _daemonRunning = false;
  bool _daemonStarting = false;
  int _daemonCheckCounter = 0;

  bool get daemonRunning => _daemonRunning;
  bool get daemonStarting => _daemonStarting;

  Future<void> initialize() async {
    _loading = true;
    notifyListeners();

    try {
      final rec = await _db.getSetting('recording');
      _recording = (rec ?? 'true') == 'true';
    } catch (e) {
      debugPrint('Error getting recording setting: $e');
    }

    _daemonRunning = await DaemonService.isDaemonRunning();

    _scheduleNextDbCheck();
    await fetchClips();
  }

  void _scheduleNextDbCheck() {
    _dbPollTimer?.cancel();
    final delaySeconds = _consecutiveNoChanges >= 10 ? 2 : 1;
    _dbPollTimer = Timer(Duration(seconds: delaySeconds), _checkDbChanges);
  }

  Future<void> _checkDbChanges() async {
    try {
      final rec = await _db.getSetting('recording');
      final newRec = (rec ?? 'true') == 'true';
      if (_recording != newRec) {
        _recording = newRec;
        notifyListeners();
      }

      final sig = await _db.getDbSignature();
      if (_lastDbSignature != null &&
          (sig.$1 != _lastDbSignature!.$1 || sig.$2 != _lastDbSignature!.$2)) {
        _lastDbSignature = sig;
        _consecutiveNoChanges = 0;
        await fetchClips(background: true);
      } else {
        _lastDbSignature = sig;
        _consecutiveNoChanges++;
      }

      // Periodically check if the background daemon is alive
      _daemonCheckCounter++;
      if (_daemonCheckCounter % 2 == 0 && !_daemonStarting) {
        final running = await DaemonService.isDaemonRunning();
        if (_daemonRunning != running) {
          _daemonRunning = running;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('DB poll error: $e');
    } finally {
      _scheduleNextDbCheck();
    }
  }

  Future<bool> startDaemon() async {
    if (_daemonStarting) return _daemonRunning;
    _daemonStarting = true;
    notifyListeners();

    try {
      final started = await DaemonService.startDaemon();
      _daemonRunning = started;
      return started;
    } catch (e) {
      debugPrint('Error starting daemon: $e');
      return false;
    } finally {
      _daemonStarting = false;
      notifyListeners();
    }
  }

  Future<void> checkDaemonStatus() async {
    final running = await DaemonService.isDaemonRunning();
    if (_daemonRunning != running) {
      _daemonRunning = running;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _dbPollTimer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> fetchClips({bool background = false}) async {
    if (!background) {
      _loading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final fetchLimit = background
          ? math.min(_clips.isNotEmpty ? _clips.length : _pageSize, _pageSize)
          : _pageSize;

      final (fetchedClips, count) = await _db.getClips(
        query: _query,
        tag: _selectedTagFilter,
        sortBy: _sortBy,
        filterPinned: _filterPinned,
        filterSaved: _filterSaved,
        limit: fetchLimit,
        offset: 0,
      );

      final countChanged = _totalCount != count;
      _clips = fetchedClips;
      _totalCount = count;
      _hasMore = _clips.length < _totalCount;

      if (!background || countChanged) {
        _tagCounts = await _db.getAllTagCounts();
        _allClipsCount = await _db.getTotalClipsCount();
      }

      if (!background) {
        _selectedIds.clear();
      } else {
        _selectedIds.removeWhere((id) => !_clips.any((c) => c.id == id));
      }
    } catch (e) {
      if (!background) {
        _error = e.toString();
      }
    } finally {
      if (!background) {
        _loading = false;
      }
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    _loadingMore = true;
    notifyListeners();

    try {
      final offset = _clips.length;
      final (newClips, _) = await _db.getClips(
        query: _query,
        tag: _selectedTagFilter,
        sortBy: _sortBy,
        filterPinned: _filterPinned,
        filterSaved: _filterSaved,
        limit: _pageSize,
        offset: offset,
        includeCount: false,
      );

      if (newClips.isEmpty) {
        _hasMore = false;
      } else {
        _clips.addAll(newClips);
        if (_clips.length > 500) {
          _clips.removeRange(0, _clips.length - 500);
        }
        _hasMore = _clips.length < _totalCount;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  List<ClipModel> get filteredAndSortedClips => _clips;

  void setQuery(String q) {
    if (_query == q) return;
    _query = q;
    _consecutiveNoChanges = 0;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      fetchClips();
    });
  }

  void setTagFilter(String? tag) {
    if (_selectedTagFilter == tag && !_filterPinned && !_filterSaved) return;
    _selectedTagFilter = tag;
    if (tag == null) {
      _filterPinned = false;
      _filterSaved = false;
    }
    _consecutiveNoChanges = 0;
    fetchClips();
  }

  void setSortBy(String sort) {
    if (_sortBy == sort) return;
    _sortBy = sort;
    _consecutiveNoChanges = 0;
    fetchClips();
  }

  void toggleFilterPinned() {
    _filterPinned = !_filterPinned;
    _consecutiveNoChanges = 0;
    fetchClips();
  }

  void toggleFilterSaved() {
    _filterSaved = !_filterSaved;
    _consecutiveNoChanges = 0;
    fetchClips();
  }

  Future<void> toggleRecording(bool value) async {
    _recording = value;
    await _db.setSetting('recording', value ? 'true' : 'false');
    notifyListeners();
  }

  void toggleSelection(int id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
    notifyListeners();
  }

  void selectAll() {
    final visible = filteredAndSortedClips;
    if (_selectedIds.length == visible.length && visible.isNotEmpty) {
      _selectedIds.clear();
    } else {
      _selectedIds.clear();
      _selectedIds.addAll(visible.map((c) => c.id));
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedIds.clear();
    notifyListeners();
  }

  void toggleMask(int id) {
    if (_unmaskedIds.contains(id)) {
      _unmaskedIds.remove(id);
    } else {
      _unmaskedIds.add(id);
    }
    notifyListeners();
  }

  void startEditing(int id, String currentText) {
    _editingId = id;
    _editText = currentText;
    notifyListeners();
  }

  void setEditText(String text) {
    _editText = text;
    notifyListeners();
  }

  void cancelEditing() {
    _editingId = null;
    _editText = '';
    notifyListeners();
  }

  Future<void> saveEditing(int id) async {
    if (_editText.trim().isEmpty) return;
    ClipModel.invalidateCache(id);
    await _db.updateClipContent(id, _editText);
    _editingId = null;
    _editText = '';
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> updateClip(int id, String content) async {
    ClipModel.invalidateCache(id);
    await _db.updateClipContent(id, content);
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> addClip(String content) async {
    if (content.trim().isEmpty) return;
    await _db.saveClip(content);
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> deleteClip(int id) async {
    ClipModel.invalidateCache(id);
    _clips.removeWhere((c) => c.id == id);
    _selectedIds.remove(id);
    _totalCount = math.max(0, _totalCount - 1);
    _allClipsCount = math.max(0, _allClipsCount - 1);
    notifyListeners();
    await _db.deleteClip(id);
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> togglePin(int id, bool currentPinned) async {
    final idx = _clips.indexWhere((c) => c.id == id);
    if (idx != -1) {
      if (_filterPinned && currentPinned) {
        _clips.removeAt(idx);
        _totalCount = math.max(0, _totalCount - 1);
        _selectedIds.remove(id);
      } else {
        _clips[idx] = _clips[idx].copyWith(pinned: !currentPinned);
      }
      notifyListeners();
    }
    await _db.togglePin(id, !currentPinned);
    if (currentPinned && _filterPinned) {
      final remainingPinned = await _db.getPinnedClips(limit: 1);
      if (remainingPinned.isEmpty) {
        _filterPinned = false;
      }
    }
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> toggleSave(int id, bool currentSaved) async {
    final idx = _clips.indexWhere((c) => c.id == id);
    if (idx != -1) {
      if (_filterSaved && currentSaved) {
        _clips.removeAt(idx);
        _totalCount = math.max(0, _totalCount - 1);
        _selectedIds.remove(id);
      } else {
        _clips[idx] = _clips[idx].copyWith(saved: !currentSaved);
      }
      notifyListeners();
    }
    await _db.toggleSave(id, !currentSaved);
    if (currentSaved && _filterSaved) {
      final remainingSaved = await _db.getClips(filterSaved: true, limit: 1);
      if (remainingSaved.$1.isEmpty) {
        _filterSaved = false;
      }
    }
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> toggleTag(ClipModel clip, String tag) async {
    final current = clip.tagList;
    final updated = current.contains(tag)
        ? current.where((t) => t != tag).toList()
        : [...current, tag];
    ClipModel.invalidateCache(clip.id);
    await _db.updateClipTags(clip.id, updated.join(','));
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> removeTag(ClipModel clip, String tag) async {
    final current = clip.tagList;
    final updated = current.where((t) => t != tag).toList();
    ClipModel.invalidateCache(clip.id);
    await _db.updateClipTags(clip.id, updated.join(','));
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> setClipTags(int clipId, List<String> tags) async {
    ClipModel.invalidateCache(clipId);
    await _db.updateClipTags(clipId, tags.join(','));
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> clearAllUnsaved() async {
    ClipModel.clearCache();
    await _db.clearUnpinnedClips();
    _consecutiveNoChanges = 0;
    await fetchClips();
  }

  Future<void> bulkDelete() async {
    if (_selectedIds.isEmpty) return;
    final idsToDelete = _selectedIds.toList();
    for (final id in idsToDelete) {
      ClipModel.invalidateCache(id);
    }
    _clips.removeWhere((c) => _selectedIds.contains(c.id));
    _totalCount = math.max(0, _totalCount - idsToDelete.length);
    _allClipsCount = math.max(0, _allClipsCount - idsToDelete.length);
    _selectedIds.clear();
    notifyListeners();

    await _db.bulkDeleteClips(idsToDelete);
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<bool> bulkPin() async {
    if (_selectedIds.isEmpty) return false;
    final ids = _selectedIds.toList();
    final shouldPin = _clips.where((c) => _selectedIds.contains(c.id)).any((c) => !c.pinned);
    if (_filterPinned && !shouldPin) {
      _clips.removeWhere((c) => ids.contains(c.id));
      _totalCount = math.max(0, _totalCount - ids.length);
      _selectedIds.clear();
    } else {
      for (int i = 0; i < _clips.length; i++) {
        if (_selectedIds.contains(_clips[i].id)) {
          _clips[i] = _clips[i].copyWith(pinned: shouldPin);
        }
      }
    }
    notifyListeners();

    await _db.bulkTogglePin(ids, shouldPin);
    if (!shouldPin && _filterPinned) {
      final remainingPinned = await _db.getPinnedClips(limit: 1);
      if (remainingPinned.isEmpty) {
        _filterPinned = false;
      }
    }
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
    return shouldPin;
  }

  Future<bool> bulkSave() async {
    if (_selectedIds.isEmpty) return false;
    final ids = _selectedIds.toList();
    final shouldSave = _clips.where((c) => _selectedIds.contains(c.id)).any((c) => !c.saved);
    if (_filterSaved && !shouldSave) {
      _clips.removeWhere((c) => ids.contains(c.id));
      _totalCount = math.max(0, _totalCount - ids.length);
      _selectedIds.clear();
    } else {
      for (int i = 0; i < _clips.length; i++) {
        if (_selectedIds.contains(_clips[i].id)) {
          _clips[i] = _clips[i].copyWith(saved: shouldSave);
        }
      }
    }
    notifyListeners();

    await _db.bulkToggleSave(ids, shouldSave);
    if (!shouldSave && _filterSaved) {
      final remainingSaved = await _db.getClips(filterSaved: true, limit: 1);
      if (remainingSaved.$1.isEmpty) {
        _filterSaved = false;
      }
    }
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
    return shouldSave;
  }

  Future<void> bulkCopy() async {
    if (_selectedIds.isEmpty) return;
    final selectedClips = _clips.where((c) => _selectedIds.contains(c.id)).toList();
    final text = selectedClips.map((c) => c.content).join('\n---\n');
    await Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> bulkMerge() async {
    if (_selectedIds.length < 2) return;
    final idsToDelete = _selectedIds.toList();
    final selectedClips = filteredAndSortedClips.where((c) => _selectedIds.contains(c.id)).toList();
    final merged = selectedClips.map((c) => c.content).join('\n');

    await _db.saveClip(merged);
    await _db.bulkDeleteClips(idsToDelete);
    _selectedIds.clear();
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<void> bulkApplyTags(Map<String, BulkTagState> pendingTags) async {
    if (_selectedIds.isEmpty) return;
    final selectedClips = _clips.where((c) => _selectedIds.contains(c.id)).toList();
    final updates = <int, String>{};

    for (final clip in selectedClips) {
      final assigned = List<String>.from(clip.tagList);
      pendingTags.forEach((tag, state) {
        if (state == BulkTagState.all) {
          if (!assigned.contains(tag)) assigned.add(tag);
        } else if (state == BulkTagState.none) {
          assigned.remove(tag);
        }
      });
      final newTags = assigned.join(',');
      updates[clip.id] = newTags;
      ClipModel.invalidateCache(clip.id);

      // Optimistically update memory representation
      final idx = _clips.indexWhere((c) => c.id == clip.id);
      if (idx != -1) {
        _clips[idx] = _clips[idx].copyWith(tags: newTags);
      }
    }

    _selectedIds.clear();
    notifyListeners();

    await _db.bulkUpdateClipTags(updates);
    _consecutiveNoChanges = 0;
    await fetchClips(background: true);
  }

  Future<int> importFiles(List<File> files) async {
    int count = 0;
    const maxFileSize = 10 * 1024 * 1024; // 10 MB limit (SEC-F-08)
    for (final file in files) {
      try {
        if (!await file.exists()) continue;
        final length = await file.length();
        if (length > maxFileSize) {
          debugPrint('Skipping file larger than 10MB: ${file.path}');
          continue;
        }
        final content = (await file.readAsString()).trim();
        if (content.isNotEmpty) {
          await _db.saveClip(content);
          count++;
        }
      } catch (e) {
        debugPrint('Error importing file ${file.path}: $e');
      }
    }
    if (count > 0) {
      _consecutiveNoChanges = 0;
      await fetchClips(background: true);
    }
    return count;
  }
}
