import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import 'sync_service.dart';

class ConnectivityAndLifecycleSync extends ConsumerStatefulWidget {
  const ConnectivityAndLifecycleSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ConnectivityAndLifecycleSync> createState() => _ConnectivityAndLifecycleSyncState();
}

class _ConnectivityAndLifecycleSyncState extends ConsumerState<ConnectivityAndLifecycleSync>
    with WidgetsBindingObserver {
  static const _debounceMs = 600;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _debounce;

  static bool _isOnline(List<ConnectivityResult> results) =>
      !results.contains(ConnectivityResult.none);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_armSubscription());
  }

  Future<void> _armSubscription() async {
    var startOnline = false;
    try {
      final initial = await Connectivity().checkConnectivity();
      startOnline = _isOnline(initial);
    } catch (_) {
      startOnline = true;
    }

    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      if (_isOnline(results)) {
        _scheduleDebouncedSync();
      }
    });

    if (startOnline) {
      _scheduleDebouncedSync();
    }
  }

  void _scheduleDebouncedSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: _debounceMs), () {
      if (!mounted) return;
      unawaited(_sync());
    });
  }

  Future<void> _sync() async {
    final db = ref.read(appDatabaseProvider);
    await SyncService.runBackgroundSync(db);
    await SyncService.scheduleSyncWhenNetworkAvailable();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_onResume());
    }
  }

  Future<void> _onResume() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    try {
      final r = await Connectivity().checkConnectivity();
      if (_isOnline(r)) {
        _scheduleDebouncedSync();
      }
    } catch (_) {
      _scheduleDebouncedSync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
