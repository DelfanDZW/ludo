import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/game/ludo_engine.dart';
import 'package:ludo/net/protocol.dart';
import 'package:ludo/net/room_client.dart';
import 'package:ludo/net/room_code.dart';
import 'package:ludo/net/room_host.dart';

/// Menunggu sampai [condition] terpenuhi, paling lama 20 detik.
Future<void> waitFor(bool Function() condition) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed.inSeconds > 20) fail('Terlalu lama menunggu.');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  group('Kode room', () {
    test('kode bisa dikembalikan menjadi alamat', () {
      for (final address in [
        '100.64.0.1',
        '100.101.102.103',
        '100.127.255.254',
        '192.168.1.5',
        '10.0.2.15',
      ]) {
        final code = encodeRoomCode(address);
        expect(code.length, 8);
        expect(decodeRoomCode(code), address);
        expect(decodeRoomCode(code.toLowerCase()), address);
        expect(decodeRoomCode(' ${code.replaceAll('-', '')} '), address);
      }
    });

    test('kode yang salah ketik ditolak', () {
      expect(decodeRoomCode(''), isNull);
      expect(decodeRoomCode('ABC'), isNull);
      expect(decodeRoomCode('ABC-DEFGH'), isNull);
      final code = encodeRoomCode('100.101.102.103');
      final last = code.endsWith('0') ? '1' : '0';
      expect(decodeRoomCode(code.substring(0, 7) + last), isNull);
    });
  });

  group('Room', () {
    late RoomHost host;
    final clients = <RoomClient>[];

    Future<RoomClient> join(String name, {bool asHost = false}) async {
      final client = await RoomClient.connect(
        address: '127.0.0.1',
        port: host.port,
        name: name,
        hostKey: asHost ? host.hostKey : null,
      );
      clients.add(client);
      return client;
    }

    /// Membuka room lain dan masuk sebagai host-nya.
    Future<RoomClient> openRoom(RoomHost other) async {
      await other.start(port: 0);
      addTearDown(other.close);
      final client = await RoomClient.connect(
        address: '127.0.0.1',
        port: other.port,
        name: 'Host',
        hostKey: other.hostKey,
      );
      addTearDown(client.close);
      return client;
    }

    setUp(() async {
      final random = Random(7);
      host = RoomHost(dice: () => random.nextInt(6) + 1);
      await host.start(port: 0);
    });

    tearDown(() async {
      for (final client in clients) {
        await client.close();
      }
      clients.clear();
      await host.close();
    });

    test('pemain masuk lobi dan memilih warna', () async {
      final a = await join('Raka', asHost: true);
      final b = await join('Budi');
      await waitFor(() => a.players.length == 2 && b.players.length == 2);
      expect(a.me!.isHost, isTrue);
      expect(b.me!.isHost, isFalse);

      b.chooseColor(a.me!.color);
      b.chooseColor(4);
      await waitFor(() => b.me!.color == 4);
      expect(a.players.map((player) => player.color).toSet().length, 2);
    });

    test('hanya host yang bisa memulai permainan', () async {
      final a = await join('Raka', asHost: true);
      final b = await join('Budi');
      await waitFor(() => a.players.length == 2);
      b.startGame();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(a.game, isNull);

      a.startGame();
      await waitFor(() => a.game != null && b.game != null);
      expect(a.game!.turn, a.me!.seat);
    });

    test('room penuh dan permainan berjalan menolak pemain baru', () async {
      final a = await join('Host', asHost: true);
      for (var i = 2; i <= 6; i++) {
        await join('Pemain $i');
      }
      await expectLater(join('Ketujuh'), throwsA(isA<RoomException>()));
      a.startGame();
      await waitFor(() => a.game != null);
      expect(a.game!.arms, 6);
      await expectLater(join('Terlambat'), throwsA(isA<RoomException>()));
    });

    test('pemain lain tidak bisa melempar di luar gilirannya', () async {
      final a = await join('Host', asHost: true);
      final b = await join('Budi');
      await waitFor(() => a.players.length == 2);
      a.startGame();
      await waitFor(() => b.game != null);
      b.roll();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(a.game!.lastRoll, isNull);
    });

    test('tiga HP menyelesaikan satu permainan dengan hasil sama', () async {
      final a = await join('Host', asHost: true);
      await join('Budi');
      await join('Citra');
      await waitFor(() => a.players.length == 3);

      void play(RoomClient client) {
        final game = client.game!;
        if (game.turn != client.me!.seat) return;
        if (game.phase == TurnPhase.rolling) client.roll();
        if (game.phase == TurnPhase.moving) client.move(game.movable.last);
      }

      for (final client in clients) {
        client.onEvent = (event) => play(client);
      }
      a.startGame();
      await waitFor(() => clients.every((client) => client.game != null));
      play(a);
      await waitFor(
        () => clients.every(
          (client) => client.game!.phase == TurnPhase.gameOver,
        ),
      );
      for (final client in clients) {
        expect(client.game!.ranking, a.game!.ranking);
        expect(client.game!.ranking.toSet(), {0, 1, 2});
      }
    });

    test('permainan tetap berjalan walaupun semua pemain diam', () async {
      final random = Random(3);
      final quick = RoomHost(
        dice: () => random.nextInt(6) + 1,
        turnLimit: const Duration(milliseconds: 1),
        waitForAnimations: false,
      );
      await quick.start(port: 0);
      addTearDown(quick.close);
      final players = <RoomClient>[];
      for (final name in ['Host', 'Budi']) {
        final client = await RoomClient.connect(
          address: '127.0.0.1',
          port: quick.port,
          name: name,
          hostKey: name == 'Host' ? quick.hostKey : null,
        );
        addTearDown(client.close);
        players.add(client);
      }
      await waitFor(() => players.first.players.length == 2);
      var automatic = 0;
      players.last.onEvent = (event) {
        if (event.isAutomatic) automatic++;
      };
      players.first.startGame();
      await waitFor(() => players.last.game?.phase == TurnPhase.gameOver);
      expect(automatic, greaterThan(50));
      expect(players.last.turnLimit, const Duration(milliseconds: 1));
    });

    test('hanya host yang bisa menambah dan menghapus NPC', () async {
      final a = await join('Host', asHost: true);
      final b = await join('Budi');
      List<String> names() => [for (final player in a.players) player.name];

      b.addNpc();
      for (var i = 0; i < 5; i++) {
        a.addNpc();
      }
      await waitFor(() => a.players.length == 6);
      expect(names(), ['Host', 'Budi', 'NPC 1', 'NPC 2', 'NPC 3', 'NPC 4']);

      final npc = a.players[2];
      b.removeNpc(npc.id);
      a.removeNpc(b.me!.id);
      a.removeNpc(npc.id);
      await waitFor(() => a.players.length == 5);
      expect(names(), ['Host', 'Budi', 'NPC 2', 'NPC 3', 'NPC 4']);
      a.addNpc();
      await waitFor(() => a.players.length == 6);
      expect(names().last, 'NPC 1');
    });

    test('NPC bertukar warna dengan pemain', () async {
      final a = await join('Host', asHost: true);
      a.addNpc();
      await waitFor(() => a.players.length == 2);
      final mine = a.me!.color;
      final wanted = a.players.last.color;
      a.chooseColor(wanted);
      await waitFor(() => a.me!.color == wanted);
      expect(a.players.last.color, mine);
    });

    test('NPC melempar dadu sendiri tanpa menunggu 30 detik', () async {
      final slow = RoomHost(dice: () => 3);
      final a = await openRoom(slow);
      a.addNpc();
      await waitFor(() => a.players.length == 2);
      final events = <GameEvent>[];
      a.onEvent = events.add;
      a.startGame();
      await waitFor(() => a.game != null);
      final watch = Stopwatch()..start();
      a.roll();
      await waitFor(() => events.length == 2);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      expect(events.last.seat, 2);
      expect(events.last.isAutomatic, isFalse);
      expect(a.game!.turn, 0);
    });

    test('pion jalan sendiri hanya kalau pilihannya satu', () async {
      // Lemparan 6 pertama punya empat pilihan, lemparan 3 cuma satu.
      final rolls = [6, 3].iterator;
      final slow = RoomHost(dice: () => (rolls..moveNext()).current);
      final a = await openRoom(slow);
      await RoomClient.connect(
        address: '127.0.0.1',
        port: slow.port,
        name: 'Budi',
      ).then((friend) => addTearDown(friend.close));
      await waitFor(() => a.players.length == 2);
      final events = <GameEvent>[];
      a.onEvent = events.add;
      a.startGame();
      await waitFor(() => a.game != null);
      a.roll();
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(events.length, 1);

      a.move(0);
      a.roll();
      await waitFor(() => events.length == 4);
      expect(events.last.move!.to, 3);
      expect(events.last.isAutomatic, isFalse);
      expect(a.game!.turn, 2);
    });

    test('satu pemain melawan tiga NPC sampai selesai', () async {
      final random = Random(5);
      final quick = RoomHost(
        dice: () => random.nextInt(6) + 1,
        turnLimit: Duration.zero,
        waitForAnimations: false,
      );
      final a = await openRoom(quick);
      for (var i = 0; i < 3; i++) {
        a.addNpc();
      }
      await waitFor(() => a.players.length == 4);
      final seats = <int>{};
      a.onEvent = (event) {
        // Hanya giliran pemain yang dianggap kehabisan waktu. Pion
        // satu-satunya jalan otomatis tanpa dianggap kehabisan waktu.
        if (event.move == null || event.seat != 0) {
          expect(event.isAutomatic, event.seat == 0);
        }
        if (event.move != null) seats.add(event.seat);
      };
      a.startGame();
      await waitFor(() => a.game?.phase == TurnPhase.gameOver);
      expect(seats, {0, 1, 2, 3});
      expect(a.game!.ranking.length, 4);
    });

    test('main lagi mengembalikan semua pemain ke lobi', () async {
      final random = Random(9);
      final quick = RoomHost(
        dice: () => random.nextInt(6) + 1,
        turnLimit: Duration.zero,
        waitForAnimations: false,
      );
      final a = await openRoom(quick);
      final friends = <RoomClient>[];
      for (final name in ['Budi', 'Citra']) {
        final friend = await RoomClient.connect(
          address: '127.0.0.1',
          port: quick.port,
          name: name,
        );
        addTearDown(friend.close);
        friends.add(friend);
      }
      final b = friends.first;
      a.addNpc();
      await waitFor(() => a.players.length == 4);
      a.startGame();
      await waitFor(() => b.game?.phase == TurnPhase.gameOver);

      await friends.last.close();
      await waitFor(() => a.players.any((player) => !player.isOnline));
      b.playAgain();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(a.game, isNotNull);

      a.playAgain();
      await waitFor(() => a.game == null && b.game == null);
      final names = [for (final player in b.players) player.name];
      expect(names, ['Host', 'Budi', 'NPC 1']);
      expect(b.players.every((player) => player.seat == null), isTrue);

      a.startGame();
      await waitFor(() => a.game != null && b.game != null);
    });

    test('pemain diberi tahu saat host menutup room', () async {
      await join('Host', asHost: true);
      final b = await join('Budi');
      await host.close();
      await waitFor(() => b.isClosed);
    });

    test('pesan rusak tidak mengganggu room', () async {
      final a = await join('Host', asHost: true);
      final socket = await WebSocket.connect('ws://127.0.0.1:${host.port}');
      socket.add('bukan json');
      socket.add('{"type":"move","pawn":"x"}');
      socket.add('{"type":"join"}');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(a.players.length, 1);
      await socket.close();
    });
  });

  test('kursi dua pemain berhadapan', () {
    expect(seatsFor(2), [0, 2]);
    expect(seatsFor(3), [0, 1, 2]);
    expect(seatsFor(6), [0, 1, 2, 3, 4, 5]);
  });
}
