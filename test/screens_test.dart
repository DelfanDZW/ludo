import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/game/board_geometry.dart';
import 'package:ludo/game/ludo_engine.dart';
import 'package:ludo/net/protocol.dart';
import 'package:ludo/ui/screens/game_screen.dart';
import 'package:ludo/ui/screens/lobby_screen.dart';
import 'package:ludo/ui/ludo_theme.dart';

import 'helpers.dart';

/// Permainan 6 orang yang semua peringkatnya sudah terisi.
const GameSnapshot finishedGame = GameSnapshot(
  pawns: [
    [82, 82, 82, 82],
    [82, 82, 82, 82],
    [82, 82, 82, 82],
    [82, 82, 82, 82],
    [82, 82, 82, 82],
    [82, 82, 30, inBase],
  ],
  turn: 4,
  phase: TurnPhase.gameOver,
  lastRoll: 2,
  movable: [],
  ranking: [3, 0, 1, 4, 2, 5],
);

GameScreen gameScreen(FakeRoom room) {
  return GameScreen(key: UniqueKey(), client: room, onExit: () {});
}

LobbyScreen lobbyScreen(FakeRoom room, {String? code}) {
  return LobbyScreen(client: room, roomCode: code, onExit: () {});
}

/// Permainan 6 orang, dan dua pion Merah sudah berada di jalur.
LudoGame startedGame(int dice) {
  return LudoGame(
    players: seatsFor(6),
    dice: () => dice,
    initialPawns: {
      0: [10, 20, inBase, inBase],
    },
  );
}

String clockText(WidgetTester tester) {
  return tester.widget<Text>(find.byKey(const Key('waktu'))).data!;
}

Color? nameColor(WidgetTester tester, int seat) {
  final box = tester.widget<Container>(find.byKey(Key('nama-$seat')));
  return (box.decoration! as BoxDecoration).color;
}

/// Menunggu animasi dadu selesai. Animasi baru dianggap selesai setelah
/// waktunya terlewati, jadi tunggunya dilebihkan sedikit.
Future<void> finishRoll(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(diceDuration + const Duration(milliseconds: 50));
  await tester.pump();
}

void main() {
  setUpAll(loadFredoka);

  testWidgets('lobi muat di semua ukuran HP', (tester) async {
    for (final size in phoneSizes) {
      useScreen(tester, size);
      for (var count = 1; count <= 6; count++) {
        final host = FakeRoom.withPlayers(count);
        await tester.pumpWidget(wrap(lobbyScreen(host, code: 'CHJ-PCSS')));
        final alone = FakeRoom.withPlayers(count, npcFrom: 1);
        await tester.pumpWidget(wrap(lobbyScreen(alone)));
        final friend = FakeRoom.withPlayers(count, myId: count - 1);
        await tester.pumpWidget(wrap(lobbyScreen(friend)));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('host memilih warna dan memulai permainan', (tester) async {
    useScreen(tester, const Size(390, 844));
    final room = FakeRoom.withPlayers(2);
    await tester.pumpWidget(wrap(lobbyScreen(room, code: 'CHJ-PCSS')));
    expect(find.text('CHJ-PCSS'), findsOneWidget);
    expect(find.text('+ NPC'), findsNWidgets(4));
    await tester.tap(find.byKey(const Key('warna-4')));
    await tester.tap(find.text('Mulai'));
    expect(room.requests, ['color 4', 'start']);
  });

  testWidgets('tombol salin memberi tanda sebentar', (tester) async {
    useScreen(tester, const Size(390, 844));
    final room = FakeRoom.withPlayers(2);
    await tester.pumpWidget(wrap(lobbyScreen(room, code: 'CHJ-PCSS')));
    await tester.tap(find.text('Salin'));
    await tester.pump();
    expect(find.text('Tersalin'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Salin'), findsOneWidget);
  });

  testWidgets('tombol mengecil selama ditekan', (tester) async {
    useScreen(tester, const Size(390, 844));
    final room = FakeRoom.withPlayers(2);
    await tester.pumpWidget(wrap(lobbyScreen(room, code: 'CHJ-PCSS')));
    final button = find.text('Mulai');
    final width = tester.getRect(button).width;
    final touch = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getRect(button).width, lessThan(width * 0.96));
    expect(room.requests, isEmpty);
    await touch.up();
    await tester.pumpAndSettle();
    expect(tester.getRect(button).width, moreOrLessEquals(width));
    expect(room.requests, ['start']);
  });

  testWidgets('host menambah dan menghapus NPC', (tester) async {
    useScreen(tester, const Size(390, 844));
    final room = FakeRoom.withPlayers(2, npcFrom: 1);
    await tester.pumpWidget(wrap(lobbyScreen(room)));
    await tester.tap(find.text('+ NPC').first);
    await tester.tap(find.text('NPC 1'));
    await tester.tap(find.text('Mulai'));
    expect(room.requests, ['add npc', 'remove npc 1', 'start']);
  });

  testWidgets('teman tidak bisa mengubah NPC', (tester) async {
    useScreen(tester, const Size(390, 844));
    final room = FakeRoom.withPlayers(3, myId: 1, npcFrom: 2);
    await tester.pumpWidget(wrap(lobbyScreen(room)));
    expect(find.text('+ NPC'), findsNothing);
    expect(find.text('Kosong'), findsNWidgets(3));
    await tester.tap(find.text('NPC 1'));
    await tester.tap(find.text('Kosong').first);
    expect(room.requests, isEmpty);
  });

  testWidgets('layar permainan muat di semua ukuran HP', (tester) async {
    for (final size in phoneSizes) {
      useScreen(tester, size);
      for (var count = 2; count <= 6; count++) {
        final game = LudoGame(players: seatsFor(count));
        final room = FakeRoom.withPlayers(count, game: GameSnapshot.of(game));
        await tester.pumpWidget(wrap(gameScreen(room)));
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('dadu')).hitTestable(), findsOneWidget);
        final board = tester.getSize(find.byKey(const Key('papan')));
        expect(board.width, greaterThan(size.width * 0.7));
      }
    }
  });

  testWidgets('nama pemain yang sedang jalan paling menonjol', (tester) async {
    useScreen(tester, const Size(390, 844));
    final game = LudoGame(players: seatsFor(6), dice: () => 3);
    final room = FakeRoom.withPlayers(6, game: GameSnapshot.of(game));
    await tester.pumpWidget(wrap(gameScreen(room)));
    expect(find.text('Giliran kamu'), findsOneWidget);
    expect(nameColor(tester, 0), textColor);
    expect(nameColor(tester, 1), isNot(textColor));

    game.roll();
    room.onEvent!(GameEvent(seat: 0, after: GameSnapshot.of(game)));
    await finishRoll(tester);
    expect(find.text('Giliran Budi'), findsOneWidget);
    expect(nameColor(tester, 0), isNot(textColor));
    expect(nameColor(tester, 1), textColor);
  });

  testWidgets('melempar dadu lalu memilih pion', (tester) async {
    useScreen(tester, const Size(390, 844));
    final game = startedGame(4);
    final room = FakeRoom.withPlayers(6, game: GameSnapshot.of(game));
    await tester.pumpWidget(wrap(gameScreen(room)));
    await tester.tap(find.byKey(const Key('dadu')));
    await tester.tap(find.byKey(const Key('dadu')));
    expect(room.requests, ['roll']);

    game.roll();
    room.onEvent!(GameEvent(seat: 0, after: GameSnapshot.of(game)));
    await finishRoll(tester);
    expect(find.text('Pilih pion yang dilingkari.'), findsOneWidget);

    final area = tester.getRect(find.byKey(const Key('papan')));
    final scale = area.width / BoardGeometry.boardSize;
    final pawn = BoardGeometry(6).pawnPosition(0, 0, 10);
    await tester.tapAt(area.topLeft + pawn * scale + const Offset(12, 12));
    expect(room.requests, ['roll', 'move 0']);
  });

  testWidgets('pion satu-satunya jalan tanpa disuruh memilih', (tester) async {
    useScreen(tester, const Size(390, 844));
    final game = LudoGame(
      players: seatsFor(6),
      dice: () => 4,
      initialPawns: {
        0: [10, inBase, inBase, inBase],
      },
    );
    final room = FakeRoom.withPlayers(6, game: GameSnapshot.of(game));
    await tester.pumpWidget(wrap(gameScreen(room)));
    game.roll();
    room.onEvent!(GameEvent(seat: 0, after: GameSnapshot.of(game)));
    await finishRoll(tester);
    expect(find.text('Kamu dapat 4, pionnya jalan otomatis.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(clockText(tester), '30');
  });

  testWidgets('waktu berjalan mundur dari 30 detik', (tester) async {
    useScreen(tester, const Size(390, 844));
    final game = startedGame(4);
    final room = FakeRoom.withPlayers(6, game: GameSnapshot.of(game));
    await tester.pumpWidget(wrap(gameScreen(room)));
    await tester.pump();
    expect(clockText(tester), '30');
    await tester.pump(const Duration(milliseconds: 6500));
    expect(clockText(tester), '24');
    await tester.pump(const Duration(seconds: 30));
    expect(clockText(tester), '0');
  });

  testWidgets('giliran NPC tanpa hitungan waktu', (tester) async {
    double clockOpacity() {
      final clock = find.ancestor(
        of: find.byKey(const Key('waktu')),
        matching: find.byType(Opacity),
      );
      return tester.widget<Opacity>(clock.first).opacity;
    }

    useScreen(tester, const Size(390, 844));
    final game = LudoGame(
      players: seatsFor(6),
      dice: () => 4,
      initialPawns: {
        1: [10, 20, inBase, inBase],
      },
    );
    final room = FakeRoom.withPlayers(
      6,
      npcFrom: 1,
      game: GameSnapshot.of(game),
    );
    await tester.pumpWidget(wrap(gameScreen(room)));
    expect(clockOpacity(), 1);

    game.roll();
    room.onEvent!(GameEvent(seat: 0, after: GameSnapshot.of(game)));
    await finishRoll(tester);
    expect(find.text('Giliran NPC 1'), findsOneWidget);
    expect(clockOpacity(), 0);

    game.roll();
    room.onEvent!(GameEvent(seat: 1, after: GameSnapshot.of(game)));
    await finishRoll(tester);
    expect(
      find.text('NPC 1 dapat 4, lagi pilih pion.'),
      findsOneWidget,
    );
  });

  testWidgets('lemparan otomatis diberi keterangan', (tester) async {
    useScreen(tester, const Size(390, 844));
    final game = startedGame(4);
    final room = FakeRoom.withPlayers(6, myId: 1, game: GameSnapshot.of(game));
    await tester.pumpWidget(wrap(gameScreen(room)));
    game.roll();
    room.onEvent!(
      GameEvent(seat: 0, after: GameSnapshot.of(game), isAutomatic: true),
    );
    await finishRoll(tester);
    expect(
      find.text('Waktu habis! Raka dapat 4, pionnya dipilih acak.'),
      findsOneWidget,
    );
    expect(clockText(tester), '0');
  });

  testWidgets('peringkat akhir muat di semua ukuran HP', (tester) async {
    for (final size in phoneSizes) {
      useScreen(tester, size);
      final room = FakeRoom.withPlayers(6, game: finishedGame);
      await tester.pumpWidget(wrap(gameScreen(room)));
      expect(tester.takeException(), isNull);
      expect(find.text('Permainan selesai'), findsOneWidget);
      expect(find.text('Bartholomeus'), findsOneWidget);
      expect(find.text('Main lagi').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('hanya host yang melihat tombol main lagi', (tester) async {
    useScreen(tester, const Size(390, 844));
    final host = FakeRoom.withPlayers(6, game: finishedGame);
    await tester.pumpWidget(wrap(gameScreen(host)));
    await tester.tap(find.text('Main lagi'));
    expect(host.requests, ['again']);

    final friend = FakeRoom.withPlayers(6, myId: 1, game: finishedGame);
    await tester.pumpWidget(wrap(gameScreen(friend)));
    expect(find.text('Main lagi'), findsNothing);
    expect(find.text('Mau main lagi? Tunggu host, ya.'), findsOneWidget);
  });

  testWidgets('layar pengganti tetap menerima kejadian', (tester) async {
    useScreen(tester, const Size(390, 844));
    final game = LudoGame(players: seatsFor(6), dice: () => 3);
    final room = FakeRoom.withPlayers(6, game: GameSnapshot.of(game));
    await tester.pumpWidget(wrap(gameScreen(room)));
    await tester.pumpWidget(wrap(gameScreen(room)));
    game.roll();
    room.onEvent!(GameEvent(seat: 0, after: GameSnapshot.of(game)));
    await finishRoll(tester);
    expect(find.text('Giliran Budi'), findsOneWidget);
  });
}
