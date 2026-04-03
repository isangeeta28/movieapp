import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/models.dart';
import '../../repositories/movie_repository.dart';

final movieListControllerProvider =
    StateNotifierProvider.family<MovieListController, AsyncValue<List<MovieItem>>, int>((ref, userId) {
  final c = MovieListController(ref.read(movieRepositoryProvider));
  c.loadInitial();
  return c;
});

class MovieListController extends StateNotifier<AsyncValue<List<MovieItem>>> {
  MovieListController(this._repo) : super(const AsyncLoading());

  final MovieRepository _repo;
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
      final (items, _) = await _repo.fetchMovies(_page);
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
      final current = state.value ?? <MovieItem>[];
      final nextPage = _page + 1;
      final (more, _) = await _repo.fetchMovies(nextPage);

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
