import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/game/ludo_engine.dart';

/// Dadu palsu yang mengeluarkan angka sesuai urutan [values].
int Function() fixedDice(List<int> values) {
  var i = 0;
  return () => values[i++];
}

void main() {
  group('Papan', () {
    test('panjang jalur mengikuti jumlah pemain', () {
      expect(LudoGame(players: [0, 1, 2, 3]).trackLength, 52);
      expect(LudoGame(players: [0, 1, 2, 3, 4]).trackLength, 65);
      expect(LudoGame(players: [0, 1, 2, 3, 4, 5]).trackLength, 78);
    });

    test('permainan 2 dan 3 orang memakai papan 4 pemain', () {
      expect(LudoGame(players: [0, 2]).arms, 4);
      expect(LudoGame(players: [0, 1, 3]).arms, 4);
    });

    test('setiap lengan punya dua petak aman', () {
      final game = LudoGame(players: [0, 1, 2, 3, 4, 5]);
      var safe = 0;
      for (var i = 0; i < game.trackLength; i++) {
        if (game.isSafeCell(i)) safe++;
      }
      expect(safe, 12);
      expect(game.isSafeCell(game.trackIndex(3, 0)!), isTrue);
      expect(game.isSafeCell(game.trackIndex(3, 8)!), isTrue);
    });

    test('pemain yang tidak sah ditolak', () {
      expect(() => LudoGame(players: [0]), throwsArgumentError);
      expect(() => LudoGame(players: [1, 1]), throwsArgumentError);
      expect(() => LudoGame(players: [0, 5]), throwsArgumentError);
    });
  });

  group('Keluar dari markas', () {
    test('angka selain 6 langsung memindahkan giliran', () {
      for (var value = 1; value <= 5; value++) {
        final game = LudoGame(players: [0, 1], dice: fixedDice([value]));
        game.roll();
        expect(game.currentColor, 1);
        expect(game.phase, TurnPhase.rolling);
      }
    });

    test('angka 6 mengeluarkan pion ke petak start', () {
      final game = LudoGame(players: [0, 1], dice: fixedDice([6]));
      game.roll();
      expect(game.movablePawns, [0, 1, 2, 3]);
      game.move(2);
      expect(game.pawnsOf(0), [inBase, inBase, 0, inBase]);
    });
  });

  group('Lemparan bonus', () {
    test('angka 6 memberi lemparan bonus tanpa batas', () {
      final game = LudoGame(players: [0, 1], dice: fixedDice([6, 6, 6, 6, 6]));
      for (var i = 0; i < 5; i++) {
        game.roll();
        expect(game.move(0).extraRoll, isTrue);
        expect(game.currentColor, 0);
      }
      expect(game.pawnsOf(0)[0], 24);
    });

    test('angka 6 tetap memberi bonus walaupun tidak ada pion yang jalan', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([6]),
        initialPawns: {
          0: [55, 55, 56, 56],
        },
      );
      game.roll();
      expect(game.phase, TurnPhase.rolling);
      expect(game.currentColor, 0);
    });

    test('memakan pion lawan memberi bonus', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([3]),
        initialPawns: {
          0: [12, inBase, inBase, inBase],
          1: [2, inBase, inBase, inBase],
        },
      );
      game.roll();
      final result = game.move(0);
      expect(result.captured.length, 1);
      expect(result.extraRoll, isTrue);
      expect(game.pawnsOf(1)[0], inBase);
      expect(game.currentColor, 0);
    });

    test('pion masuk finish memberi bonus', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([2]),
        initialPawns: {
          0: [54, 10, inBase, inBase],
        },
      );
      game.roll();
      final result = game.move(0);
      expect(result.reachedFinish, isTrue);
      expect(result.extraRoll, isTrue);
      expect(game.currentColor, 0);
    });

    test('dua alasan bonus sekaligus tetap satu lemparan', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([6, 1]),
        initialPawns: {
          0: [9, inBase, inBase, inBase],
          1: [2, inBase, inBase, inBase],
        },
      );
      game.roll();
      expect(game.move(0).captured.length, 1);
      game.roll();
      expect(game.move(0).extraRoll, isFalse);
      expect(game.currentColor, 1);
    });
  });

  group('Memakan pion', () {
    test('dua pion bertumpuk di petak biasa pulang semua', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([3]),
        initialPawns: {
          0: [12, inBase, inBase, inBase],
          1: [2, 2, 20, inBase],
        },
      );
      game.roll();
      expect(game.move(0).captured.length, 2);
      expect(game.pawnsOf(1), [inBase, inBase, 20, inBase]);
    });

    test('pion di petak berbintang tidak bisa dimakan', () {
      for (final step in [0, 8]) {
        final game = LudoGame(
          players: [0, 1],
          dice: fixedDice([3]),
          initialPawns: {
            0: [10 + step, inBase, inBase, inBase],
            1: [step, inBase, inBase, inBase],
          },
        );
        game.roll();
        final result = game.move(0);
        expect(result.captured, isEmpty);
        expect(result.extraRoll, isFalse);
        expect(game.pawnsOf(1)[0], step);
      }
    });

    test('tumpukan pion tidak menghalangi lawan', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([5]),
        initialPawns: {
          0: [12, inBase, inBase, inBase],
          1: [2, 2, inBase, inBase],
        },
      );
      game.roll();
      expect(game.move(0).to, 17);
      expect(game.pawnsOf(1), [2, 2, inBase, inBase]);
    });

    test('pion di jalur finish tidak bisa dimakan', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([1]),
        initialPawns: {
          0: [51, inBase, inBase, inBase],
          1: [38, 39, inBase, inBase],
        },
      );
      game.roll();
      expect(game.move(0).captured, isEmpty);
      expect(game.pawnsOf(1), [38, 39, inBase, inBase]);
    });
  });

  group('Finish dan peringkat', () {
    test('angka dadu harus pas untuk masuk finish', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([3]),
        initialPawns: {
          0: [54, 53, inBase, inBase],
        },
      );
      game.roll();
      expect(game.movablePawns, [1]);
    });

    test('permainan lanjut sampai semua peringkat terisi', () {
      final game = LudoGame(
        players: [0, 1, 2],
        dice: fixedDice([1, 2, 3, 1]),
        initialPawns: {
          0: [55, 56, 56, 56],
          1: [10, inBase, inBase, inBase],
          2: [53, 56, 56, 56],
        },
      );
      game.roll();
      expect(game.move(0).extraRoll, isFalse);
      expect(game.ranking, [0]);
      expect(game.phase, TurnPhase.rolling);
      expect(game.currentColor, 1);

      game.roll();
      game.move(0);
      game.roll();
      game.move(0);
      expect(game.ranking, [0, 2, 1]);
      expect(game.phase, TurnPhase.gameOver);
      expect(() => game.roll(), throwsStateError);
    });

    test('pemain yang sudah selesai dilewati', () {
      final game = LudoGame(
        players: [0, 1, 2],
        dice: fixedDice([1, 2, 2]),
        initialPawns: {
          0: [55, 56, 56, 56],
        },
      );
      game.roll();
      game.move(0);
      game.roll();
      game.roll();
      expect(game.currentColor, 1);
    });
  });

  group('Urutan giliran', () {
    test('langkah yang tidak sah ditolak', () {
      final game = LudoGame(
        players: [0, 1],
        dice: fixedDice([2]),
        initialPawns: {
          0: [5, inBase, inBase, inBase],
        },
      );
      expect(() => game.move(0), throwsStateError);
      game.roll();
      expect(() => game.roll(), throwsStateError);
      expect(() => game.move(1), throwsStateError);
      expect(game.pawnsOf(0)[0], 5);
    });
  });

  group('Simulasi permainan penuh', () {
    for (var count = 2; count <= 6; count++) {
      test('100 permainan dengan $count pemain selalu selesai', () {
        final random = Random(count);
        for (var round = 0; round < 100; round++) {
          final colors = [for (var i = 0; i < count; i++) i];
          final game = LudoGame(
            players: colors,
            dice: () => random.nextInt(6) + 1,
          );
          var turns = 0;
          while (game.phase != TurnPhase.gameOver) {
            expect(turns++, lessThan(100000));
            if (game.phase == TurnPhase.rolling) {
              game.roll();
            } else {
              final options = game.movablePawns;
              game.move(options[random.nextInt(options.length)]);
            }
          }
          expect(game.ranking.toSet(), colors.toSet());
          expect(game.ranking.length, count);
        }
      });
    }
  });
}
