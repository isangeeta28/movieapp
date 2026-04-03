import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import '../data/app_database.dart';
import '../data/providers.dart';
import '../models/models.dart';
import '../network/api_client.dart';

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.read(apiClientProvider), ref.read(appDatabaseProvider));
});

class UserRepository {
  UserRepository(this._apiClient, this._db);

  final ApiClient _apiClient;
  final AppDatabase _db;

  static int? _parseTotalPages(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString());
  }

  static const int _offlineTotalPages = 3;
  static List<UserListItem> _offlineSeedUsersForPage(int page) {
    const perPage = 6;
    final start = (page - 1) * perPage + 1;
    return List.generate(perPage, (i) {
      final id = start + i;
      return UserListItem(
        id: id,
        firstName: 'Offline',
        lastName: 'User',
        avatar: 'https://reqres.in/img/faces/${((id - 1) % 12) + 1}-image.jpg',
      );
    });
  }

  Future<(List<UserListItem>, int?)> fetchUsers(int page) async {
    try {
      final res = await _apiClient.getWithRetry(
        '$reqresApiBase/users',
        queryParameters: {'page': page},
        options: reqresOptions(),
      );
      final data = (res.data['data'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(UserListItem.fromJson)
          .toList();
      final totalPages = _parseTotalPages(res.data['total_pages']);
      return (data, totalPages);
    } catch (_) {
      return (_offlineSeedUsersForPage(page), _offlineTotalPages);
    }
  }

  Future<int> createUser({required String name, required String job, required bool online}) async {
    if (online) {
      try {
        final res = await _apiClient.dio.post(
          '$reqresApiBase/users',
          data: {'name': name, 'job': job},
          options: reqresOptions(),
        );
        final remoteId = res.data['id']?.toString();
        if (remoteId == null || remoteId.isEmpty) {
          return _db.addUser(name: name, job: job, remoteId: null, isSynced: false);
        }
        return _db.addUser(name: name, job: job, remoteId: remoteId, isSynced: true);
      } catch (_) {
        return _db.addUser(name: name, job: job, remoteId: null, isSynced: false);
      }
    }
    return _db.addUser(name: name, job: job, isSynced: false);
  }

  Stream<List<User>> watchLocalUsers() => _db.watchAllUsers();

  List<UserListItem> mapUsersToDirectoryItems(List<User> rows) {
    return rows
        .where((u) => u.isSynced)
        .map(
          (u) => UserListItem.fromLocalRow(
            localId: u.id,
            name: u.name,
            job: u.job,
            remoteId: u.remoteId,
          ),
        )
        .toList();
  }
}
