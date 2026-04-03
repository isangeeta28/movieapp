import 'package:flutter/material.dart';

class ReconnectingBanner extends StatelessWidget {
  const ReconnectingBanner({super.key, required this.show, this.message});

  final bool show;
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.amber.shade100,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        message ?? 'Reconnecting...',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    );
  }
}
