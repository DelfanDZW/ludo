import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/game/auto_player.dart';
import 'package:ludo/game/ludo_engine.dart';

/// Pion merah yang pernah terpilih dalam 300 kali percobaan.
Set<int> choices(
  int Function(LudoGame game, Random random) pick,
  List<int> red,
  int dice, {
  List<int> yellow = const [inBase, inBase, inBase, inBase],
}) {
  final random = Random(1);
  final result = <int>{};
  for (var i = 0; i < 300; i++) {
    final game = LudoGame(
      players: [0, 1],
      dice: () => dice,
      initialPawns: {0: red, 1: yellow},
    );
    game.roll();
    result.add(pick(game, random));
  }
  return result;
}

void main() {
  group('Pemain yang waktunya habis', () {
    test('pion di papan dipilih acak dan didahulukan', () {
      const red = [5, inBase, 20, inBase];
      expect(choices(pickPawnAutomatically, red, 3), {0, 2});
      expect(choices(pickPawnAutomatically, red, 6), {0, 2});
    });

    test('pion di markas dipilih kalau tidak ada pion di papan', () {
      const red = [inBase, inBase, inBase, inBase];
      expect(choices(pickPawnAutomatically, red, 6), {0, 1, 2, 3});
    });

    test('pion yang tidak bisa jalan tidak dipilih', () {
      expect(choices(pickPawnAutomatically, [55, 10, 56, inBase], 4), {1});
      expect(choices(pickPawnAutomatically, [55, inBase, 56, 56], 6), {1});
    });
  });

  group('NPC', () {
    test('memakan pion lawan kalau bisa', () {
      // Langkah 48 milik kuning sama dengan langkah 9 milik merah.
      const yellow = [48, inBase, inBase, inBase];
      const red = [20, 5, 52, inBase];
      expect(choices(pickPawnForNpc, red, 4, yellow: yellow), {1});
    });

    test('tidak mengincar pion lawan di petak aman', () {
      // Langkah 47 milik kuning sama dengan petak bintang di langkah 8.
      const yellow = [47, inBase, inBase, inBase];
      const red = [20, 4, inBase, inBase];
      expect(choices(pickPawnForNpc, red, 4, yellow: yellow), {0});
    });

    test('mendahulukan finish, lalu keluar dari markas', () {
      expect(choices(pickPawnForNpc, [50, inBase, 56, 56], 6), {0});
      expect(choices(pickPawnForNpc, [5, inBase, inBase, 56], 6), {1, 2});
    });

    test('menjalankan pion paling depan kalau sudah ada dua di papan', () {
      expect(choices(pickPawnForNpc, [5, 20, inBase, inBase], 6), {1});
      expect(choices(pickPawnForNpc, [20, 20, 5, inBase], 3), {0, 1});
    });
  });
}
