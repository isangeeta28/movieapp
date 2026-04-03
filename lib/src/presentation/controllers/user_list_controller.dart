import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../models/models.dart';
import '../../repositories/user_repository.dart';
import '../../sync/sync_service.dart';

final userListControllerProvider = StateNotifierProvider<UserListController, AsyncValue<List<UserListItem>>>((ref) {
  final c = UserListController(
    ref.read(userRepositoryProvider),
    ref.read(appDatabaseProvider),
  );
  c.loadInitial();
  return c;
});

class UserListController extends StateNotifier<AsyncValue<List<UserListItem>>> {
  UserListController(this._repo, this._db) : super(const AsyncLoading());

  final UserRepository _repo;
  final AppDatabase _db;
  int _page = 1;
  bool _loadingMore = false;

  bool _exhausted = false;

  bool get hasMorePages => !_exhausted;

  bool get isLoadingMore => _loadingMore;

  Future<void> loadInitial() async {
    state = const AsyncLoading();
    _page = 1;
    _exhausted = false;
    try {
      await SyncService.runBackgroundSync(_db);
      final (items, _) = await _repo.fetchUsers(_page);
      if (items.isEmpty) _exhausted = true;
      state = AsyncData(items);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> loadMore() async {
    if (_loadingMore || _exhausted) return;
    _loadingMore = true;
    try {
      final current = state.value ?? <UserListItem>[];
      final nextPage = _page + 1;
      final (more, _) = await _repo.fetchUsers(nextPage);

      if (more.isEmpty) {
        _exhausted = true;
        return;
      }

      _page = nextPage;
      state = AsyncData([...current, ...more]);
    } catch (_) {
    } finally {
      _loadingMore = false;
    }
  }
}
