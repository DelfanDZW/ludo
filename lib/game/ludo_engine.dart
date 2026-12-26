/// Aturan inti game ludo untuk 2-6 pemain.
///
/// Tidak ada kode tampilan atau jaringan di sini, supaya aturannya gampang
/// diuji. Yang menjalankan [LudoGame] cuma HP host.
library;

import 'dart:math';

const int pawnsPerPlayer = 4;

const int cellsPerArm = 13;

/// Jumlah petak berwarna di jalur finish, sebelum segitiga tengah.
const int homeColumnLength = 5;

/// Jarak petak bintang abu-abu dari petak start di setiap lengan.
const int safeStarOffset = 8;

/// Nilai langkah untuk pion yang masih berada di markas.
const int inBase = -1;

enum TurnPhase {
  rolling,
  moving,

  /// Semua peringkat sudah terisi.
  gameOver,
}

/// Pion lawan yang dipulangkan ke markas.
class CapturedPawn {
  const CapturedPawn(this.color, this.pawn);

  final int color;
  final int pawn;
}

/// Hasil satu langkah pion. Tampilan memakainya untuk menggerakkan pion.
class MoveResult {
  const MoveResult({
    required this.color,
    required this.pawn,
    required this.from,
    required this.to,
    required this.captured,
    required this.reachedFinish,
    required this.extraRoll,
  });

  final int color;
  final int pawn;
  final int from;
  final int to;
  final List<CapturedPawn> captured;
  final bool reachedFinish;
  final bool extraRoll;
}

/// Satu permainan ludo.
///
/// Posisi pion disimpan sebagai jumlah langkah dari petak start warnanya:
/// * [inBase]                         : di markas
/// * 0 sampai [lastTrackStep]         : di jalur umum
/// * setelah itu, sebanyak 5 petak    : di jalur finish miliknya
/// * [finishStep]                     : di segitiga tengah
class LudoGame {
  /// [players] berisi nomor kursi yang terisi, searah jarum jam mulai dari
  /// kursi host. Di file ini `color` berarti nomor kursi, bukan warna yang
  /// dipilih pemain di lobi.
  ///
  /// [dice] dan [initialPawns] hanya perlu diisi saat pengujian.
  LudoGame({
    required List<int> players,
    int Function()? dice,
    Map<int, List<int>>? initialPawns,
  }) : players = List.unmodifiable([...players]..sort()),
       arms = max(4, players.length),
       _dice = dice ?? _secureDice {
    if (players.length < 2 || players.length > 6) {
      throw ArgumentError('Jumlah pemain harus 2 sampai 6.');
    }
    if (players.toSet().length != players.length) {
      throw ArgumentError('Setiap pemain harus memakai warna berbeda.');
    }
    if (players.any((color) => color < 0 || color >= arms)) {
      throw ArgumentError('Ada warna yang tidak tersedia di papan ini.');
    }
    for (final color in players) {
      _pawns[color] = [
        ...(initialPawns?[color] ?? List.filled(pawnsPerPlayer, inBase)),
      ];
    }
  }

  static final Random _random = Random.secure();
  /// Memakai acak yang aman supaya angkanya tidak bisa ditebak.
  static int _secureDice() => _random.nextInt(6) + 1;

  final List<int> players;

  /// Jumlah lengan papan. Permainan 2-3 orang memakai papan 4 pemain.
  final int arms;

  final int Function() _dice;
  final Map<int, List<int>> _pawns = {};
  final List<int> _ranking = [];

  /// Urutan di dalam [players], bukan nomor kursinya.
  int _turn = 0;

  TurnPhase _phase = TurnPhase.rolling;
  TurnPhase get phase => _phase;

  int? _lastRoll;

  /// Angka dadu terakhir, atau null kalau dadu belum pernah dilempar.
  int? get lastRoll => _lastRoll;

  int get currentColor => players[_turn];
  int get trackLength => arms * cellsPerArm;

  /// Langkah terakhir di jalur umum sebelum berbelok ke jalur finish.
  int get lastTrackStep => trackLength - 2;
  int get finishStep => lastTrackStep + homeColumnLength + 1;

  /// Urutan pemain yang sudah selesai, mulai dari juara 1.
  List<int> get ranking => List.unmodifiable(_ranking);

  /// Salinan yang hanya bisa dibaca.
  List<int> pawnsOf(int color) => List.unmodifiable(_pawns[color]!);

  bool hasFinished(int color) =>
      _pawns[color]!.every((step) => step == finishStep);

  /// Nomor petak di jalur umum, atau null kalau pion tidak berada di sana.
  int? trackIndex(int color, int step) {
    if (step < 0 || step > lastTrackStep) return null;
    return (color * cellsPerArm + step) % trackLength;
  }

  /// Petak start dan petak bintang abu-abu selalu aman.
  bool isSafeCell(int index) {
    final offset = index % cellsPerArm;
    return offset == 0 || offset == safeStarOffset;
  }

  /// Nomor pion yang boleh dijalankan dengan angka dadu saat ini.
  List<int> get movablePawns {
    final value = _lastRoll;
    if (_phase != TurnPhase.moving || value == null) return const [];
    return _movableWith(value);
  }

  /// Setelah dilempar ada tiga kemungkinan:
  /// * ada pion yang bisa jalan, lanjut ke [move];
  /// * dapat 6 tapi tidak ada yang bisa jalan, tetap boleh melempar lagi;
  /// * selain itu, giliran pindah ke pemain berikutnya.
  int roll() {
    if (_phase != TurnPhase.rolling) {
      throw StateError('Dadu belum boleh dilempar.');
    }
    final value = _dice();
    _lastRoll = value;
    if (_movableWith(value).isNotEmpty) {
      _phase = TurnPhase.moving;
    } else if (value != 6) {
      _nextTurn();
    }
    return value;
  }

  /// Menjalankan pion sekaligus memakan pion lawan di petak tujuan.
  ///
  /// Lemparan tambahan didapat dari angka 6, memakan pion, atau masuk finish.
  /// Dapat dua sekaligus pun tambahannya tetap satu. Pemain yang semua
  /// pionnya sudah finish tidak mendapat tambahan lagi.
  MoveResult move(int pawn) {
    if (!movablePawns.contains(pawn)) {
      throw StateError('Pion ini tidak boleh dijalankan.');
    }
    final color = currentColor;
    final value = _lastRoll!;
    final from = _pawns[color]![pawn];
    final to = _targetStep(from, value)!;
    _pawns[color]![pawn] = to;

    final captured = _captureAt(color, to);
    final reachedFinish = to == finishStep;
    final playerDone = hasFinished(color);
    final extraRoll =
        !playerDone && (value == 6 || captured.isNotEmpty || reachedFinish);

    if (playerDone) _ranking.add(color);
    if (players.length - _ranking.length == 1) {
      _ranking.add(players.firstWhere((c) => !_ranking.contains(c)));
      _phase = TurnPhase.gameOver;
    } else if (extraRoll) {
      _phase = TurnPhase.rolling;
    } else {
      _nextTurn();
    }

    return MoveResult(
      color: color,
      pawn: pawn,
      from: from,
      to: to,
      captured: captured,
      reachedFinish: reachedFinish,
      extraRoll: extraRoll,
    );
  }

  List<int> _movableWith(int value) {
    final pawns = _pawns[currentColor]!;
    return [
      for (var i = 0; i < pawns.length; i++)
        if (_targetStep(pawns[i], value) != null) i,
    ];
  }

  /// Langkah tujuan pion, atau null kalau pion tidak bisa jalan.
  int? _targetStep(int step, int value) {
    if (step == inBase) return value == 6 ? 0 : null;
    final target = step + value;
    return target <= finishStep ? target : null;
  }

  /// Memulangkan semua pion lawan di petak tujuan, kecuali di petak aman.
  List<CapturedPawn> _captureAt(int color, int step) {
    final captured = <CapturedPawn>[];
    final index = trackIndex(color, step);
    if (index == null || isSafeCell(index)) return captured;
    for (final other in players) {
      if (other == color) continue;
      final pawns = _pawns[other]!;
      for (var i = 0; i < pawns.length; i++) {
        if (trackIndex(other, pawns[i]) == index) {
          pawns[i] = inBase;
          captured.add(CapturedPawn(other, i));
        }
      }
    }
    return captured;
  }

  /// Memindahkan giliran ke pemain berikutnya yang belum selesai.
  void _nextTurn() {
    do {
      _turn = (_turn + 1) % players.length;
    } while (_ranking.contains(players[_turn]));
    _phase = TurnPhase.rolling;
  }
}
