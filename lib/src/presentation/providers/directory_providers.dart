import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../models/models.dart';
import '../../repositories/user_repository.dart';

final localDirectoryUsersProvider = StreamProvider<List<UserListItem>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final repo = ref.watch(userRepositoryProvider);
  return db.watchAllUsers().map(repo.mapUsersToDirectoryItems);
});
