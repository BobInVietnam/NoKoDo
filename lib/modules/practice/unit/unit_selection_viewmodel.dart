// item_grid_viewmodel.dart
import 'package:flutter/foundation.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/unit.dart';

class UnitSelectionViewModel extends ChangeNotifier {
  final RepoManager repoManager;
  List<Unit> _units = [];
  bool _loading = true;

  List<Unit> get units => _units;
  bool get loading => _loading;

  UnitSelectionViewModel({
    required this.repoManager
  }) {
    fetchUnits();
  }

  bool _disposed = false;
  String? syncMessage;

  Future<void> fetchUnits() async {
    _loading = true;
    syncMessage = null;
    try {
      var offline = false;
      final units = await repoManager.getUnitList(onOffline: () => offline = true);
      if (_disposed) return;
      _units = units;
      if (offline) {
        syncMessage = 'Không thể đồng bộ. Đang dùng danh sách bài tập đã lưu.';
      }
    } catch (_) {
      if (_disposed) return;
      syncMessage = 'Không thể tải danh sách bài tập. Không có dữ liệu đã lưu.';
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}