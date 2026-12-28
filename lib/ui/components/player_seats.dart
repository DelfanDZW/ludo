import 'package:flutter/widgets.dart';

import '../../net/protocol.dart';
import '../board_painters.dart';
import '../ludo_theme.dart';

const Color _emptySeatColor = Color(0xFFCFCFCB);
const Color _emptyPawnColor = Color(0xFFD2D2CE);

/// Semua kursi di lobi, tiga per baris.
class PlayerSeats extends StatelessWidget {
  const PlayerSeats({
    super.key,
    required this.players,
    required this.myId,
    required this.onAddNpc,
    required this.onRemoveNpc,
  });

  final List<RoomPlayer> players;
  final int? myId;

  /// Dipanggil saat kursi kosong diketuk. Null kalau bukan host.
  final VoidCallback? onAddNpc;

  /// Dipanggil saat NPC diketuk. Null kalau bukan host.
  final void Function(int id)? onRemoveNpc;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var first = 0; first < maxPlayers; first += 3)
          Padding(
            padding: EdgeInsets.only(top: first == 0 ? 0 : 10),
            child: Row(
              children: [
                for (var i = first; i < first + 3; i++) ...[
                  if (i > first) const SizedBox(width: 10),
                  Expanded(
                    child: _buildSeat(i < players.length ? players[i] : null),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSeat(RoomPlayer? player) {
    final remove = onRemoveNpc;
    VoidCallback? onTap;
    if (player == null) {
      onTap = onAddNpc;
    } else if (player.isNpc && remove != null) {
      onTap = () => remove(player.id);
    }
    return Semantics(
      button: onTap != null,
      child: PressScale(
        onPressed: onTap,
        child: _Seat(
          player: player,
          isMe: player != null && player.id == myId,
          isEditable: onTap != null,
        ),
      ),
    );
  }
}

/// Satu kursi di lobi. Kursi kosong bergaris putus-putus.
class _Seat extends StatelessWidget {
  const _Seat({
    required this.player,
    required this.isMe,
    required this.isEditable,
  });

  /// Null berarti kursinya kosong.
  final RoomPlayer? player;
  final bool isMe;

  /// True kalau kursi ini bisa diketuk untuk menambah atau menghapus NPC.
  final bool isEditable;

  @override
  Widget build(BuildContext context) {
    final guest = player;
    if (guest == null) {
      return CustomPaint(
        painter: const DashedBorderPainter(color: _emptySeatColor, radius: 18),
        child: _buildBody(
          const PawnIcon(
            size: 48,
            color: _emptyPawnColor,
            background: fieldColor,
          ),
          isEditable
              ? Text(
                  '+ NPC',
                  style: bodyStyle.copyWith(fontWeight: FontWeight.w600),
                )
              : Text(
                  'Kosong',
                  style: labelStyle.copyWith(color: hintTextColor),
                ),
          null,
        ),
      );
    }
    final colors = playerColors[guest.color];
    String? note;
    if (guest.isHost) note = 'Host';
    if (guest.isNpc && isEditable) note = 'Hapus';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(18),
      ),
      child: _buildBody(
        PawnIcon(size: 48, color: colors.main, background: colors.slot),
        Text(
          isMe ? 'Kamu' : guest.name,
          style: bodyStyle.copyWith(fontWeight: FontWeight.w600, height: 1.25),
        ),
        note == null
            ? null
            : Text(
                note,
                style: labelStyle.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
      ),
    );
  }

  Widget _buildBody(Widget icon, Widget name, Widget? note) {
    return SizedBox(
      height: 118,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [icon, const SizedBox(height: 4), name, ?note],
            ),
          ),
        ),
      ),
    );
  }
}
