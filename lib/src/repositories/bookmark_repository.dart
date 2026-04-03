import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/app_database.dart';
import '../data/providers.dart';
import '../models/models.dart';

final bookmarkRepositoryProvider = Provider<BookmarkRepository>((ref) {
  return BookmarkRepository(ref.read(appDatabaseProvider));
});

class BookmarkRepository {
  BookmarkRepository(this._db);

  final AppDatabase _db;

  Future<void> toggleBookmark({required int userLocalId, required String? userRemoteId, required MovieItem movie}) async {
    final current = await _db.watchBookmarksForUser(userLocalId).first;
    final exists = current.any((b) => b.movieId == movie.id);
    if (exists) {
      await _db.removeBookmark(userLocalId, movie.id);
      return;
    }
    await _db.addBookmark(
      userLocalId: userLocalId,
      userRemoteId: userRemoteId,
      movieId: movie.id,
      title: movie.title,
      posterPath: movie.posterPath,
      releaseDate: movie.releaseDate,
      overview: movie.overview,
      isSynced: false,
    );
  }

  Stream<List<Bookmark>> watchUserBookmarks(int userLocalId) => _db.watchBookmarksForUser(userLocalId);
}
