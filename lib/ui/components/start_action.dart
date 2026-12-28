import 'package:flutter/widgets.dart';

import '../ludo_theme.dart';

/// Tombol mulai untuk host, atau pesan menunggu untuk pemain lain.
class StartAction extends StatelessWidget {
  const StartAction({
    super.key,
    required this.isHost,
    required this.playerCount,
    required this.onStart,
  });

  final bool isHost;
  final int playerCount;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    if (!isHost) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: fieldColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          'Tunggu host mulai, ya.',
          textAlign: TextAlign.center,
          style: bodyStyle.copyWith(fontSize: 17, fontWeight: FontWeight.w500),
        ),
      );
    }
    final canStart = playerCount >= 2;
    return LudoButton(
      label: canStart ? 'Mulai' : 'Minimal 2 pemain dulu',
      background: primaryColor,
      foreground: cellColor,
      minHeight: 56,
      onPressed: canStart ? onStart : null,
    );
  }
}
