import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../repositories/user_repository.dart';
import '../../sync/sync_service.dart';

final createUserControllerProvider = Provider<CreateUserController>((ref) {
  return CreateUserController(
    ref.read(userRepositoryProvider),
    ref.read(appDatabaseProvider),
  );
});

class CreateUserController {
  CreateUserController(this._repo, this._db);

  final UserRepository _repo;
  final AppDatabase _db;

  Future<int> create(String name, String job) async {
    final connectivity = await Connectivity().checkConnectivity();
    final online = !connectivity.contains(ConnectivityResult.none);


    final id = await _repo.createUser(name: name, job: job, online: online);

    if (online) {
      await SyncService.runBackgroundSync(_db);
    } else {
      await SyncService.scheduleSyncWhenNetworkAvailable();
    }
    return id;
  }
}
