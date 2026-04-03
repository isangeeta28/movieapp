import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import 'src/app.dart';
import 'src/data/app_database.dart';
import 'src/sync/sync_service.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    final db = AppDatabase();
    await SyncService.runBackgroundSync(db, closeDatabaseWhenDone: true);
    return true;
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    'sync-task-id',
    SyncService.workmanagerTaskName,
    frequency: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.connected),
  );
 
  await SyncService.scheduleSyncWhenNetworkAvailable();
  runApp(const ProviderScope(child: MovieApp()));
}
