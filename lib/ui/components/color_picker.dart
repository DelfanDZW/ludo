import 'package:flutter/widgets.dart';

import '../../net/protocol.dart';
import '../ludo_theme.dart';

/// Pilihan warna pemain. Warna yang dipakai pemain lain tampak pudar.
class ColorPicker extends StatelessWidget {
  const ColorPicker({
    super.key,
    required this.players,
    required this.mine,
    required this.onSelected,
  });

  final List<RoomPlayer> players;

  /// Nomor warna pemain di HP ini.
  final int? mine;
  final void Function(int color) onSelected;

  @override
  Widget build(BuildContext context) {
    // Warna NPC tetap bisa dipilih, karena NPC akan bertukar warna.
    final used = {
      for (final player in players)
        if (!player.isNpc) player.color,
    };
    return Row(
      children: [
        for (var color = 0; color < playerColors.length; color++)
          Expanded(
            child: Semantics(
              button: true,
              selected: color == mine,
              label: playerColors[color].name,
              child: PressScale(
                key: Key('warna-$color'),
                onPressed: () => onSelected(color),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == mine ? textColor : cellColor,
                        width: 3,
                      ),
                    ),
                    child: Opacity(
                      opacity: used.contains(color) && color != mine ? 0.25 : 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: playerColors[color].main,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
