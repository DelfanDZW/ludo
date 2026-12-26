/// Bentuk pesan yang dikirim antara HP host dan HP pemain.
library;

import 'dart:convert';

import '../game/ludo_engine.dart';

const int roomPort = 40404;

/// Naikkan angkanya kalau bentuk pesan berubah, supaya APK lama ditolak.
const int protocolVersion = 4;

/// Termasuk NPC.
const int maxPlayers = 6;
const int maxNameLength = 12;

/// Batas waktu untuk melempar dadu, dan juga untuk memilih pion.
/// Ubah angka ini kalau waktunya terlalu cepat atau terlalu lama.
const Duration defaultTurnLimit = Duration(seconds: 30);

/// Jeda NPC sebelum melempar dadu, dan juga sebelum menjalankan pion.
/// Ubah angka ini kalau NPC bermain terlalu cepat atau terlalu lambat.
const Duration npcPause = Duration(milliseconds: 1200);

/// Lama animasi. Host ikut menghitungnya supaya waktu pemain tidak berkurang.
const Duration diceDuration = Duration(milliseconds: 500);
const Duration stepDuration = Duration(milliseconds: 170);
const Duration returnDuration = Duration(milliseconds: 450);

/// Lama animasi satu langkah pion, termasuk pion lawan yang pulang.
Duration moveDuration(MoveResult move) {
  return stepDuration * (move.to - move.from) +
      returnDuration * move.captured.length;
}

/// Membaca pesan. Hasilnya null kalau isinya rusak.
Map<String, dynamic>? decodeMessage(Object? data) {
  if (data is! String) return null;
  try {
    final value = jsonDecode(data);
    return value is Map<String, dynamic> ? value : null;
  } on FormatException {
    return null;
  }
}

/// Kursi yang terisi. Dua pemain duduk berhadapan.
List<int> seatsFor(int playerCount) {
  if (playerCount == 2) return [0, 2];
  return [for (var seat = 0; seat < playerCount; seat++) seat];
}

class RoomPlayer {
  const RoomPlayer({
    required this.id,
    required this.name,
    required this.color,
    required this.isHost,
    required this.isOnline,
    required this.seat,
    this.isNpc = false,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> json) {
    return RoomPlayer(
      id: json['id'] as int,
      name: json['name'] as String,
      color: json['color'] as int,
      isHost: json['host'] as bool,
      isOnline: json['online'] as bool,
      seat: json['seat'] as int?,
      isNpc: json['npc'] as bool,
    );
  }

  final int id;
  final String name;

  /// Urutan di daftar `playerColors`.
  final int color;
  final bool isHost;
  final bool isOnline;

  /// Lengan papan milik pemain, atau null selama masih di lobi.
  final int? seat;

  /// True kalau pemain ini dimainkan oleh HP host.
  final bool isNpc;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'color': color,
      'host': isHost,
      'online': isOnline,
      'seat': seat,
      'npc': isNpc,
    };
  }
}

/// Keadaan papan yang dikirim host setiap kali ada perubahan.
class GameSnapshot {
  const GameSnapshot({
    required this.pawns,
    required this.turn,
    required this.phase,
    required this.lastRoll,
    required this.movable,
    required this.ranking,
  });

  factory GameSnapshot.of(LudoGame game) {
    return GameSnapshot(
      pawns: [
        for (var seat = 0; seat < game.arms; seat++)
          game.players.contains(seat) ? game.pawnsOf(seat) : const <int>[],
      ],
      turn: game.currentColor,
      phase: game.phase,
      lastRoll: game.lastRoll,
      movable: game.movablePawns,
      ranking: game.ranking,
    );
  }

  factory GameSnapshot.fromJson(Map<String, dynamic> json) {
    return GameSnapshot(
      pawns: [
        for (final steps in json['pawns'] as List<dynamic>)
          (steps as List<dynamic>).cast<int>().toList(),
      ],
      turn: json['turn'] as int,
      phase: TurnPhase.values.byName(json['phase'] as String),
      lastRoll: json['lastRoll'] as int?,
      movable: (json['movable'] as List<dynamic>).cast<int>().toList(),
      ranking: (json['ranking'] as List<dynamic>).cast<int>().toList(),
    );
  }

  /// Langkah pion setiap kursi. Kursi kosong berisi daftar kosong.
  final List<List<int>> pawns;

  /// Kursi yang sedang mendapat giliran.
  final int turn;
  final TurnPhase phase;
  final int? lastRoll;
  final List<int> movable;

  /// Kursi yang sudah selesai, mulai dari juara 1.
  final List<int> ranking;

  int get arms => pawns.length;

  Map<String, Object?> toJson() {
    return {
      'pawns': pawns,
      'turn': turn,
      'phase': phase.name,
      'lastRoll': lastRoll,
      'movable': movable,
      'ranking': ranking,
    };
  }
}

/// Satu kejadian di papan, yaitu lemparan dadu atau langkah pion.
class GameEvent {
  const GameEvent({
    required this.seat,
    required this.after,
    this.move,
    this.isAutomatic = false,
  });

  final int seat;

  final GameSnapshot after;

  /// Null berarti kejadian ini lemparan dadu.
  final MoveResult? move;

  /// True kalau dijalankan otomatis karena waktu pemain habis.
  final bool isAutomatic;
}

/// Kursinya tidak ikut ditulis karena sudah ada di pesan `moved`.
Map<String, Object?> moveToJson(MoveResult move) {
  return {
    'pawn': move.pawn,
    'from': move.from,
    'to': move.to,
    'captured': [
      for (final item in move.captured) [item.color, item.pawn],
    ],
    'finish': move.reachedFinish,
    'extra': move.extraRoll,
  };
}

MoveResult moveFromJson(int seat, Map<String, dynamic> json) {
  return MoveResult(
    color: seat,
    pawn: json['pawn'] as int,
    from: json['from'] as int,
    to: json['to'] as int,
    captured: [
      for (final item in json['captured'] as List<dynamic>)
        CapturedPawn((item as List<dynamic>)[0] as int, item[1] as int),
    ],
    reachedFinish: json['finish'] as bool,
    extraRoll: json['extra'] as bool,
  );
}
