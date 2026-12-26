import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/game/board_geometry.dart';
import 'package:ludo/game/ludo_engine.dart';

void main() {
  for (final arms in [4, 5, 6]) {
    group('Papan $arms pemain', () {
      final board = BoardGeometry(arms);
      final game = LudoGame(players: [for (var i = 0; i < arms; i++) i]);

      test('jumlah langkah sama dengan mesin game', () {
        expect(board.trackLength, game.trackLength);
        expect(board.lastTrackStep, game.lastTrackStep);
        expect(board.finishStep, game.finishStep);
      });

      test('setiap langkah pion pindah ke petak sebelahnya', () {
        for (var color = 0; color < arms; color++) {
          for (var step = 0; step < board.finishStep - 1; step++) {
            final from = board.pawnPosition(color, 0, step);
            final to = board.pawnPosition(color, 0, step + 1);
            final distance = (to - from).distance / board.cellSize;
            expect(distance, inInclusiveRange(0.9, 1.45));
          }
        }
      });

      test('semua posisi berada di dalam papan', () {
        for (var color = 0; color < arms; color++) {
          for (var pawn = 0; pawn < pawnsPerPlayer; pawn++) {
            for (var step = inBase; step <= board.finishStep; step++) {
              final position = board.pawnPosition(color, pawn, step);
              expect(position.dx, inInclusiveRange(10, 390));
              expect(position.dy, inInclusiveRange(10, 390));
            }
          }
        }
      });
    });
  }
}
