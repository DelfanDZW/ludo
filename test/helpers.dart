import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/net/protocol.dart';
import 'package:ludo/net/room_client.dart';

/// Ukuran layar HP kecil, sedang, dan besar dalam dp.
const List<Size> phoneSizes = [Size(320, 568), Size(360, 640), Size(430, 932)];

/// Memuat font asli, karena pengujian Flutter tidak memuatnya sendiri.
Future<void> loadFredoka() async {
  final loader = FontLoader('Fredoka');
  for (final name in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('fonts/Fredoka-$name.ttf').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

/// Mengatur ukuran layar pengujian.
void useScreen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// Membungkus satu layar tanpa menjalankan seluruh aplikasi.
Widget wrap(Widget screen) {
  return WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, child) => screen,
  );
}

/// Sambungan palsu, jadi layar bisa diuji tanpa jaringan.
class FakeRoom extends ChangeNotifier implements RoomClient {
  FakeRoom({required this.players, required this.myId, this.game});

  /// Room berisi [count] pemain. Nama terakhir sepanjang batas maksimal.
  /// Pemain mulai nomor [npcFrom] adalah NPC.
  factory FakeRoom.withPlayers(
    int count, {
    int myId = 0,
    int npcFrom = maxPlayers,
    GameSnapshot? game,
  }) {
    const names = ['Raka', 'Budi', 'Citra', 'Dimas', 'Eka', 'Bartholomeus'];
    final seats = seatsFor(count);
    return FakeRoom(
      myId: myId,
      game: game,
      players: [
        for (var i = 0; i < count; i++)
          RoomPlayer(
            id: i,
            name: i < npcFrom ? names[i] : 'NPC ${i - npcFrom + 1}',
            color: i,
            isHost: i == 0,
            isOnline: true,
            seat: game == null ? null : seats[i],
            isNpc: i >= npcFrom,
          ),
      ],
    );
  }

  final int myId;

  /// Permintaan yang dikirim layar, sesuai urutannya.
  final List<String> requests = [];

  @override
  final List<RoomPlayer> players;

  @override
  GameSnapshot? game;

  @override
  void Function(GameEvent event)? onEvent;

  @override
  Duration get turnLimit => defaultTurnLimit;

  @override
  bool get isClosed => false;

  @override
  RoomPlayer? get me => players.firstWhere((player) => player.id == myId);

  @override
  void chooseColor(int color) => requests.add('color $color');

  @override
  void addNpc() => requests.add('add npc');

  @override
  void removeNpc(int id) => requests.add('remove npc $id');

  @override
  void startGame() => requests.add('start');

  @override
  void playAgain() => requests.add('again');

  @override
  void roll() => requests.add('roll');

  @override
  void move(int pawn) => requests.add('move $pawn');

  @override
  Future<void> close() async {}
}
