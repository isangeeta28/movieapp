import 'package:flutter/material.dart';

import 'presentation/screens/user_list_screen.dart';
import 'sync/connectivity_sync_binding.dart';

class MovieApp extends StatelessWidget {
  const MovieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Assignment',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const ConnectivityAndLifecycleSync(
        child: UserListScreen(),
      ),
    );
  }
}
