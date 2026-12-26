import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../net/protocol.dart';
import '../net/room_client.dart';
import 'board_painters.dart';
import 'ludo_theme.dart';

const Color _emptySeatColor = Color(0xFFCFCFCB);
const Color _emptyPawnColor = Color(0xFFD2D2CE);

/// Ruang tunggu sebelum permainan dimulai.
class LobbyScreen extends StatelessWidget {
  const LobbyScreen({
    super.key,
    required this.client,
    required this.roomCode,
    required this.onExit,
  });

  final RoomClient client;

  /// Hanya terisi di HP host yang tersambung ke jaringan.
  final String? roomCode;
  final VoidCallback onExit;

  bool get _isHost => client.me?.isHost ?? false;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final isCompact = MediaQuery.sizeOf(context).height < 720;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: padding.top + (isCompact ? 84 : 148),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const RepaintBoundary(
                child: CustomPaint(painter: BoardPicturePainter(middle: 0.5)),
              ),
              Positioned(
                top: padding.top + 8,
                right: 16,
                child: LudoButton(
                  label: 'Keluar',
                  background: textColor,
                  foreground: cellColor,
                  fontSize: 16,
                  minHeight: 48,
                  onPressed: onExit,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: cellColor,
              borderRadius: sheetBorder,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
                    child: _buildContent(),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(28, 0, 28, 24 + padding.bottom),
                  child: _buildAction(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    final code = roomCode;
    final players = client.players;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (code == null) ...[
          Text('Lobi', style: titleStyle.copyWith(fontSize: 42)),
          if (_isHost)
            const Text(
              'HP kamu belum tersambung ke WiFi. Sekarang cuma bisa lawan NPC.',
              style: labelStyle,
            ),
        ] else ...[
          const Text('Kode room', style: labelStyle),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    code,
                    style: titleStyle.copyWith(fontSize: 42, letterSpacing: 1),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _CopyButton(code: code),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Text('Pemain (${players.length}/$maxPlayers)', style: labelStyle),
        const SizedBox(height: 8),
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
        const SizedBox(height: 20),
        const Text('Warna kamu', style: labelStyle),
        const SizedBox(height: 6),
        _buildColors(),
      ],
    );
  }

  /// Host mengetuk kursi kosong untuk menambah NPC, dan NPC untuk menghapus.
  Widget _buildSeat(RoomPlayer? player) {
    VoidCallback? onTap;
    if (_isHost && player == null) onTap = client.addNpc;
    if (_isHost && player != null && player.isNpc) {
      onTap = () => client.removeNpc(player.id);
    }
    return Semantics(
      button: onTap != null,
      child: PressScale(
        onPressed: onTap,
        child: _Seat(
          player: player,
          isMe: player != null && player.id == client.me?.id,
          isEditable: onTap != null,
        ),
      ),
    );
  }

  Widget _buildColors() {
    // Warna NPC tetap bisa dipilih, karena NPC akan bertukar warna.
    final used = {
      for (final player in client.players)
        if (!player.isNpc) player.color,
    };
    final mine = client.me?.color;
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
                onPressed: () => client.chooseColor(color),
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

  Widget _buildAction() {
    if (!_isHost) {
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
    final canStart = client.players.length >= 2;
    return LudoButton(
      label: canStart ? 'Mulai' : 'Minimal 2 pemain dulu',
      background: primaryColor,
      foreground: cellColor,
      minHeight: 56,
      onPressed: canStart ? client.startGame : null,
    );
  }
}

/// Tulisannya berubah sebentar setelah kode room tersalin.
class _CopyButton extends StatefulWidget {
  const _CopyButton({required this.code});

  final String code;

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  /// Berjalan selama tulisan "Tersalin" tampil.
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.code));
    _timer?.cancel();
    setState(() {
      _timer = Timer(const Duration(seconds: 2), () {
        setState(() => _timer = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCopied = _timer != null;
    // Lebar minimalnya pas untuk "Tersalin", jadi kode room tidak bergeser.
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 104),
      child: LudoButton(
        label: isCopied ? 'Tersalin' : 'Salin',
        background: isCopied ? textColor : fieldColor,
        foreground: isCopied ? cellColor : textColor,
        fontSize: 16,
        minHeight: 48,
        onPressed: _copy,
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
