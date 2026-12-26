import 'dart:math';

import 'ludo_engine.dart';

/// Dipakai saat waktu pemain habis. Pionnya acak, tapi yang sudah di papan
/// didahulukan.
int pickPawnAutomatically(LudoGame game, Random random) {
  final steps = game.pawnsOf(game.currentColor);
  final movable = game.movablePawns;
  final onBoard = [
    for (final pawn in movable)
      if (steps[pawn] != inBase) pawn,
  ];
  return _pickAny(onBoard.isEmpty ? movable : onBoard, random);
}

/// Prioritas NPC: makan pion lawan, masuk finish, keluar dari markas selama
/// pionnya di papan belum dua, lalu yang paling depan.
int pickPawnForNpc(LudoGame game, Random random) {
  final steps = game.pawnsOf(game.currentColor);
  final movable = game.movablePawns;
  final targets = {
    for (final pawn in movable)
      pawn: steps[pawn] == inBase ? 0 : steps[pawn] + game.lastRoll!,
  };
  final onBoard = steps.where((step) {
    return step != inBase && step != game.finishStep;
  });
  final furthest = movable.map((pawn) => steps[pawn]).reduce(max);
  final choices = [
    movable.where((pawn) => _canCaptureAt(game, targets[pawn]!)),
    movable.where((pawn) => targets[pawn] == game.finishStep),
    if (onBoard.length < 2) movable.where((pawn) => steps[pawn] == inBase),
    movable.where((pawn) => steps[pawn] == furthest),
  ];
  final best = choices.firstWhere((pawns) => pawns.isNotEmpty);
  return _pickAny(best.toList(), random);
}

int _pickAny(List<int> pawns, Random random) {
  return pawns[random.nextInt(pawns.length)];
}

bool _canCaptureAt(LudoGame game, int step) {
  final color = game.currentColor;
  final index = game.trackIndex(color, step);
  if (index == null || game.isSafeCell(index)) return false;
  return game.players.any((other) {
    if (other == color) return false;
    return game.pawnsOf(other).any((pawn) {
      return game.trackIndex(other, pawn) == index;
    });
  });
}
