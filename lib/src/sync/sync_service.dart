import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:workmanager/workmanager.dart';

import '../config.dart';
import '../data/app_database.dart';
import '../network/api_client.dart';


class SyncService {
  static const String workmanagerTaskName = 'sync-task';


  static const String workmanagerOneOffUniqueName = 'reqres-pending-sync';

  static Future<void> scheduleSyncWhenNetworkAvailable() async {
    if (kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await Workmanager().registerOneOffTask(
        workmanagerOneOffUniqueName,
        workmanagerTaskName,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(seconds: 30),
      );
    } catch (_) {
    
    }
  }


  static String? _remoteIdFromResponse(dynamic data) {
    if (data is! Map) return null;
    final id = data['id'];
    if (id == null) return null;
    return id.toString();
  }

  /// [closeDatabaseWhenDone] — use `true` only for a standalone [AppDatabase] (e.g. WorkManager isolate).
  /// The Riverpod [appDatabaseProvider] instance must never be closed here.
  static Future<void> runBackgroundSync(AppDatabase db, {bool closeDatabaseWhenDone = false}) async {
    final api = ApiClient();

    try {
      final users = await db.getUnsyncedUsers();
      for (final user in users) {
        try {
          final response = await api.dio.post(
            '$reqresApiBase/users',
            data: {'name': user.name, 'job': user.job},
            options: reqresOptions(),
          );
          final remoteId = _remoteIdFromResponse(response.data);
          if (remoteId == null || remoteId.isEmpty) continue;
          await db.markUserSynced(user.id, remoteId);
        } catch (_) {
         
        }
      }

      final bookmarks = await db.getUnsyncedBookmarks();
      for (final bookmark in bookmarks) {
        try {
          final linkedUser = await db.getUserById(bookmark.userLocalId);
          final remoteUserId = linkedUser?.remoteId;
          if (remoteUserId == null) continue;

          var serverSynced = false;
          try {
            await api.dio.post(
              '$reqresApiBase/users',
              data: {
                'type': 'bookmark',
                'userId': remoteUserId,
                'movieId': bookmark.movieId,
                'title': bookmark.title,
              },
              options: reqresOptions(),
            );
            serverSynced = true;
          } catch (_) {
           
          }

          if (serverSynced) {
            await db.markBookmarkSynced(bookmark.id, userRemoteId: remoteUserId);
          }
        } catch (_) {
        
        }
      }
    } finally {
      if (closeDatabaseWhenDone) {
        await db.close();
      }
      api.dispose();
    }
  }
}
