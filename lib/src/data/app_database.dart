import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

part 'app_database.g.dart';

class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get job => text()();
  TextColumn get remoteId => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
}

class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get userLocalId => integer()();
  TextColumn get userRemoteId => text().nullable()();
  IntColumn get movieId => integer()();
  TextColumn get title => text()();
  TextColumn get posterPath => text().nullable()();
  TextColumn get releaseDate => text().nullable()();
  TextColumn get overview => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
}

class Movies extends Table {
  IntColumn get movieId => integer()();
  TextColumn get title => text()();
  TextColumn get posterPath => text().nullable()();
  TextColumn get releaseDate => text().nullable()();
  TextColumn get overview => text().nullable()();
  DateTimeColumn get fetchedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {movieId};
}

@DriftDatabase(tables: [Users, Bookmarks, Movies])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          await m.createAll();
        },
      );

  Future<int> addUser({required String name, required String job, String? remoteId, bool isSynced = false}) {
    return into(users).insert(
      UsersCompanion.insert(
        name: name,
        job: job,
        remoteId: Value(remoteId),
        isSynced: Value(isSynced),
      ),
    );
  }

  Future<void> markUserSynced(int localId, String remoteId) {
    return (update(users)..where((u) => u.id.equals(localId))).write(
      UsersCompanion(remoteId: Value(remoteId), isSynced: const Value(true)),
    );
  }

  Future<List<User>> getUnsyncedUsers() => (select(users)..where((u) => u.isSynced.equals(false))).get();

  Stream<List<User>> watchAllUsers() {
    return (select(users)..orderBy([(u) => OrderingTerm(expression: u.id, mode: OrderingMode.desc)])).watch();
  }

  Future<User?> getUserById(int localId) => (select(users)..where((u) => u.id.equals(localId))).getSingleOrNull();

  Future<int> addBookmark({
    required int userLocalId,
    String? userRemoteId,
    required int movieId,
    required String title,
    String? posterPath,
    String? releaseDate,
    String? overview,
    bool isSynced = false,
  }) {
    return into(bookmarks).insert(
      BookmarksCompanion.insert(
        userLocalId: userLocalId,
        userRemoteId: Value(userRemoteId),
        movieId: movieId,
        title: title,
        posterPath: Value(posterPath),
        releaseDate: Value(releaseDate),
        overview: Value(overview),
        isSynced: Value(isSynced),
      ),
    );
  }

  Future<void> removeBookmark(int userLocalId, int movieId) {
    return (delete(bookmarks)..where((b) => b.userLocalId.equals(userLocalId) & b.movieId.equals(movieId))).go();
  }

  Future<List<Bookmark>> getUnsyncedBookmarks() {
    return (select(bookmarks)..where((b) => b.isSynced.equals(false))).get();
  }

  Future<void> markBookmarkSynced(int bookmarkId, {required String userRemoteId}) {
    return (update(bookmarks)..where((b) => b.id.equals(bookmarkId))).write(
      BookmarksCompanion(userRemoteId: Value(userRemoteId), isSynced: const Value(true)),
    );
  }

  Stream<List<Bookmark>> watchBookmarksForUser(int userLocalId) {
    return (select(bookmarks)..where((b) => b.userLocalId.equals(userLocalId))).watch();
  }

  Future<void> upsertMovies(List<MovieItem> items) async {
    await transaction(() async {
      for (final item in items) {
        await into(movies).insertOnConflictUpdate(
          MoviesCompanion.insert(
            movieId: Value(item.id),
            title: item.title,
            posterPath: Value(item.posterPath),
            releaseDate: Value(item.releaseDate),
            overview: Value(item.overview),
          ),
        );
      }
    });
  }

  Future<int> getCachedMoviesCount() async {
    final rows = await selectOnly(movies).get();
    return rows.length;
  }

  Future<List<MovieItem>> getCachedMoviesPage({required int page, int pageSize = 20}) async {
    final offset = (page - 1) * pageSize;
    final rows = await (select(movies)
          ..orderBy([(m) => OrderingTerm(expression: m.fetchedAt, mode: OrderingMode.asc)])
          ..limit(pageSize, offset: offset))
        .get();

    return rows
        .map((row) => MovieItem(
              id: row.movieId,
              title: row.title,
              posterPath: row.posterPath,
              releaseDate: row.releaseDate,
              overview: row.overview,
            ))
        .toList();
  }

  Future<MovieItem?> getCachedMovie(int movieId) async {
    final row = await (select(movies)..where((m) => m.movieId.equals(movieId))).getSingleOrNull();
    if (row == null) return null;
    return MovieItem(
      id: row.movieId,
      title: row.title,
      posterPath: row.posterPath,
      releaseDate: row.releaseDate,
      overview: row.overview,
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'movie_assignment.sqlite'));
    return NativeDatabase(file);
  });
}
