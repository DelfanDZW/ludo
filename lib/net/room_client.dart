import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'protocol.dart';

/// Alasan gagal bergabung yang bisa langsung ditampilkan ke pemain.
class RoomException implements Exception {
  const RoomException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sambungan satu pemain ke HP host. HP host juga memakainya untuk bermain.
class RoomClient extends ChangeNotifier {
  RoomClient._(this._socket) {
    _socket.pingInterval = const Duration(seconds: 5);
    _socket.listen(
      _receive,
      onError: (Object error) {},
      onDone: _handleDone,
    );
  }

  /// Menunggu sampai host menerima pemain ini. Kalau host tidak ketemu atau
  /// menolak, hasilnya [RoomException]. Hanya HP host yang mengisi [hostKey].
  static Future<RoomClient> connect({
    required String address,
    required String name,
    String? hostKey,
    int port = roomPort,
  }) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    final WebSocket socket;
    try {
      socket = await WebSocket.connect(
        'ws://$address:$port',
        customClient: http,
      );
    } on Exception {
      throw const RoomException(
        'Host-nya tidak ketemu. Cek kode room-nya, dan pastikan kedua HP '
        'ada di WiFi atau Tailscale yang sama.',
      );
    }
    final client = RoomClient._(socket);
    client._send({
      'type': 'join',
      'version': protocolVersion,
      'name': name,
      'hostKey': hostKey,
    });
    await client._joined.future;
    return client;
  }

  final WebSocket _socket;
  final Completer<void> _joined = Completer<void>();
  bool _disposed = false;

  int? _myId;
  List<RoomPlayer> _players = const [];
  GameSnapshot? _game;
  Duration _turnLimit = defaultTurnLimit;
  bool _isClosed = false;

  /// Dipanggil setiap ada lemparan dadu atau langkah pion.
  void Function(GameEvent event)? onEvent;

  List<RoomPlayer> get players => _players;

  /// Keadaan papan terakhir, atau null selama masih di lobi.
  GameSnapshot? get game => _game;

  Duration get turnLimit => _turnLimit;

  bool get isClosed => _isClosed;

  RoomPlayer? get me {
    for (final player in _players) {
      if (player.id == _myId) return player;
    }
    return null;
  }

  /// Semua di bawah ini hanya permintaan. Host yang memutuskan.
  void chooseColor(int color) => _send({'type': 'color', 'color': color});

  /// NPC, tombol Mulai, dan Main lagi hanya bisa diatur dari HP host.
  void addNpc() => _send({'type': 'addNpc'});
  void removeNpc(int id) => _send({'type': 'removeNpc', 'id': id});

  void startGame() => _send({'type': 'start'});
  void playAgain() => _send({'type': 'again'});
  void roll() => _send({'type': 'roll'});
  void move(int pawn) => _send({'type': 'move', 'pawn': pawn});

  Future<void> close() async {
    await _socket.close();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _send(Map<String, Object?> message) {
    if (_socket.readyState == WebSocket.open) {
      _socket.add(jsonEncode(message));
    }
  }

  void _receive(Object? data) {
    final message = decodeMessage(data);
    if (message == null || _disposed) return;
    switch (message['type']) {
      case 'welcome':
        _myId = message['id'] as int;
        if (!_joined.isCompleted) _joined.complete();
      case 'rejected':
        if (!_joined.isCompleted) {
          _joined.completeError(RoomException(message['message'] as String));
        }
      case 'players':
        _players = _readPlayers(message);
        notifyListeners();
      case 'lobby':
        _players = _readPlayers(message);
        _game = null;
        notifyListeners();
      case 'started':
        _players = _readPlayers(message);
        _game = _readGame(message);
        _turnLimit = Duration(milliseconds: message['limit'] as int);
        notifyListeners();
      case 'rolled':
        _emit(message, null);
      case 'moved':
        _emit(message, message['move'] as Map<String, dynamic>);
    }
  }

  /// [move] null berarti kejadiannya lemparan dadu.
  void _emit(Map<String, dynamic> message, Map<String, dynamic>? move) {
    final seat = message['seat'] as int;
    final after = _readGame(message);
    _game = after;
    onEvent?.call(
      GameEvent(
        seat: seat,
        after: after,
        move: move == null ? null : moveFromJson(seat, move),
        isAutomatic: message['auto'] as bool,
      ),
    );
  }

  List<RoomPlayer> _readPlayers(Map<String, dynamic> message) {
    return [
      for (final item in message['players'] as List<dynamic>)
        RoomPlayer.fromJson(item as Map<String, dynamic>),
    ];
  }

  GameSnapshot _readGame(Map<String, dynamic> message) {
    return GameSnapshot.fromJson(message['game'] as Map<String, dynamic>);
  }

  void _handleDone() {
    _isClosed = true;
    if (!_joined.isCompleted) {
      _joined.completeError(
        const RoomException('Sambungannya ditutup host. Coba lagi.'),
      );
    }
    if (!_disposed) notifyListeners();
  }
}
