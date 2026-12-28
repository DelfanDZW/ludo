import 'package:flutter/widgets.dart';

import '../../net/protocol.dart';
import '../../net/room_client.dart';
import '../components/color_picker.dart';
import '../components/player_seats.dart';
import '../components/room_code_panel.dart';
import '../components/sheet_page.dart';
import '../components/start_action.dart';
import '../ludo_theme.dart';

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
    final isCompact = MediaQuery.sizeOf(context).height < 720;
    return SheetPage(
      pictureMiddle: 0.5,
      headerHeight: isCompact ? 84 : 148,
      headerAction: LudoButton(
        label: 'Keluar',
        background: textColor,
        foreground: cellColor,
        fontSize: 16,
        minHeight: 48,
        onPressed: onExit,
      ),
      footer: StartAction(
        isHost: _isHost,
        playerCount: client.players.length,
        onStart: client.startGame,
      ),
      child: _buildContent(),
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
        ] else
          RoomCodePanel(code: code),
        const SizedBox(height: 18),
        Text('Pemain (${players.length}/$maxPlayers)', style: labelStyle),
        const SizedBox(height: 8),
        PlayerSeats(
          players: players,
          myId: client.me?.id,
          onAddNpc: _isHost ? client.addNpc : null,
          onRemoveNpc: _isHost ? client.removeNpc : null,
        ),
        const SizedBox(height: 20),
        const Text('Warna kamu', style: labelStyle),
        const SizedBox(height: 6),
        ColorPicker(
          players: players,
          mine: client.me?.color,
          onSelected: client.chooseColor,
        ),
      ],
    );
  }
}
