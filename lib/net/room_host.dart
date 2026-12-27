import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../game/auto_player.dart';
import '../game/ludo_engine.dart';
import 'protocol.dart';

/// Pemain di dalam room, baik orang maupun NPC.
class _Member {
  _Member({
    required this.id,
    required this.name,
    required this.color,
    this.socket,
    this.isHost = false,
  });

  /// Sambungan ke HP pemain. NPC tidak memilikinya.
  final WebSocket? socket;
  final int id;
  final String name;
  final bool isHost;
  int color;
  int? seat;
  bool isOnline = true;

  bool get isNpc => socket == null;

  RoomPlayer get player {
    return RoomPlayer(
      id: id,
      name: name,
      color: color,
      isHost: isHost,
      isOnline: isOnline,
      seat: seat,
      isNpc: isNpc,
    );
  }
}

/// Server yang berjalan di HP host.
///
/// Semua aturan diperiksa di sini. HP pemain hanya mengirim permintaan,
/// sehingga tidak ada pemain yang bisa mengubah dadu atau posisi pion.
class RoomHost {
  /// [dice], [turnLimit], dan [waitForAnimations] hanya diisi saat pengujian.
  RoomHost({
    this.dice,
    this.turnLimit = defaultTurnLimit,
    this.waitForAnimations = true,
  });

  /// Jeda antara lemparan otomatis dan pion yang jalan otomatis.
  static const Duration _automaticPause = Duration(seconds: 1);

  final int Function()? dice;
  final Duration turnLimit;
  final bool waitForAnimations;
  final Random _random = Random();

  /// Kunci rahasia supaya hanya HP ini yang dikenali sebagai host.
  final String hostKey = List.generate(
    16,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  final List<_Member> _members = [];
  HttpServer? _server;
  LudoGame? _game;
  Timer? _timer;
  int _nextId = 0;

  /// Nomor pintu yang benar-benar terbuka.
  int get port => _server!.port;

  /// Isi [port] dengan 0 supaya nomornya dipilih sistem.
  Future<void> start({int port = roomPort}) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _server = server;
    server.listen(_accept);
  }

  Future<void> close() async {
    _timer?.cancel();
    final server = _server;
    _server = null;
    for (final member in [..._members]) {
      await member.socket?.close();
    }
    _members.clear();
    await server?.close(force: true);
  }

  /// Pemain harus mengirim `join` dulu. Pesan setelahnya masuk ke [_handle].
  Future<void> _accept(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(request);
    socket.pingInterval = const Duration(seconds: 5);
    _Member? member;
    socket.listen(
      (data) {
        final message = decodeMessage(data);
        if (message == null) return;
        final current = member;
        if (current == null) {
          member = _join(socket, message);
        } else {
          _handle(current, message);
        }
      },
      onError: (Object error) {},
      onDone: () {
        final current = member;
        if (current != null) _leave(current);
      },
    );
  }

  _Member? _join(WebSocket socket, Map<String, dynamic> message) {
    final name = message['name'];
    if (message['type'] != 'join' || name is! String) return null;

    String? problem;
    if (message['version'] != protocolVersion) {
      problem = 'Versi aplikasimu beda dengan host. Pasang APK yang sama dulu.';
    } else if (_game != null) {
      problem = 'Permainannya sudah mulai.';
    } else if (_members.length >= maxPlayers) {
      problem = 'Room-nya sudah penuh.';
    }
    if (problem != null) {
      _send(socket, {'type': 'rejected', 'message': problem});
      socket.close();
      return null;
    }

    final member = _Member(
      socket: socket,
      id: _nextId++,
      name: _cleanName(name),
      color: _freeColor(),
      isHost: message['hostKey'] == hostKey,
    );
    _members.add(member);
    _send(socket, {'type': 'welcome', 'id': member.id});
    _broadcastPlayers();
    return member;
  }

  int _freeColor() {
    final used = {for (final member in _members) member.color};
    var color = 0;
    while (used.contains(color)) {
      color++;
    }
    return color;
  }

  String _cleanName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Pemain';
    if (trimmed.length <= maxNameLength) return trimmed;
    return trimmed.substring(0, maxNameLength);
  }

  /// Jenis pesan baru dari pemain didaftarkan di sini.
  void _handle(_Member member, Map<String, dynamic> message) {
    switch (message['type']) {
      case 'color':
        _changeColor(member, message['color']);
      case 'addNpc':
        if (member.isHost) _addNpc();
      case 'removeNpc':
        if (member.isHost) _removeNpc(message['id']);
      case 'start':
        if (member.isHost) _startGame();
      case 'again':
        if (member.isHost) _returnToLobby();
      case 'roll':
        _roll(member);
      case 'move':
        _move(member, message['pawn']);
    }
  }

  void _changeColor(_Member member, Object? color) {
    if (_game != null || color is! int) return;
    if (color < 0 || color >= maxPlayers) return;
    for (final other in _members) {
      if (other.color != color) continue;
      if (!other.isNpc) return;
      // NPC mengalah dan bertukar warna dengan pemain.
      other.color = member.color;
    }
    member.color = color;
    _broadcastPlayers();
  }

  void _addNpc() {
    if (_game != null || _members.length >= maxPlayers) return;
    final names = {for (final member in _members) member.name};
    var number = 1;
    while (names.contains('NPC $number')) {
      number++;
    }
    _members.add(
      _Member(id: _nextId++, name: 'NPC $number', color: _freeColor()),
    );
    _broadcastPlayers();
  }

  void _removeNpc(Object? id) {
    if (_game != null) return;
    _members.removeWhere((member) => member.isNpc && member.id == id);
    _broadcastPlayers();
  }

  void _startGame() {
    if (_game != null || _members.length < 2) return;
    // Host duduk di kursi 0, jadi host selalu mendapat giliran pertama.
    _members.sort((a, b) => a.isHost ? -1 : (b.isHost ? 1 : a.id - b.id));
    final seats = seatsFor(_members.length);
    for (var i = 0; i < _members.length; i++) {
      _members[i].seat = seats[i];
    }
    final game = LudoGame(players: seats, dice: dice);
    _game = game;
    _broadcast({
      'type': 'started',
      'players': _playersJson(),
      'limit': turnLimit.inMilliseconds,
      'game': GameSnapshot.of(game).toJson(),
    });
    _startTimer(Duration.zero);
  }

  /// Pemain dan NPC-nya tetap sama. Yang sudah terputus dikeluarkan.
  void _returnToLobby() {
    if (_game?.phase != TurnPhase.gameOver) return;
    _game = null;
    _members.removeWhere((member) => !member.isOnline);
    for (final member in _members) {
      member.seat = null;
    }
    _broadcast({'type': 'lobby', 'players': _playersJson()});
  }

  void _roll(_Member member) {
    final game = _game;
    if (game == null || game.phase != TurnPhase.rolling) return;
    if (game.currentColor != member.seat) return;
    _rollDice(game, isAutomatic: false);
  }

  void _move(_Member member, Object? pawn) {
    final game = _game;
    if (game == null || pawn is! int) return;
    if (game.currentColor != member.seat) return;
    if (!game.movablePawns.contains(pawn)) return;
    _movePawn(game, pawn, isAutomatic: false);
  }

  /// [isAutomatic] true kalau waktu pemain habis. NPC tidak termasuk.
  void _rollDice(LudoGame game, {required bool isAutomatic}) {
    final seat = game.currentColor;
    game.roll();
    _broadcast({
      'type': 'rolled',
      'seat': seat,
      'auto': isAutomatic,
      'game': GameSnapshot.of(game).toJson(),
    });
    // Pion langsung jalan setelah lemparan otomatis, atau kalau pilihannya
    // cuma satu.
    final movable = game.movablePawns.length;
    _startTimer(
      diceDuration,
      isPawnNext: movable == 1 || (isAutomatic && movable > 0),
    );
  }

  void _movePawn(LudoGame game, int pawn, {required bool isAutomatic}) {
    final seat = game.currentColor;
    final result = game.move(pawn);
    _broadcast({
      'type': 'moved',
      'seat': seat,
      'auto': isAutomatic,
      'move': moveToJson(result),
      'game': GameSnapshot.of(game).toJson(),
    });
    _startTimer(moveDuration(result));
  }

  /// Lama [animation] ditambahkan supaya waktu pemain tidak ikut berkurang.
  /// Dengan [isPawnNext], pion langsung jalan tanpa menunggu waktu habis lagi.
  void _startTimer(Duration animation, {bool isPawnNext = false}) {
    _timer?.cancel();
    final game = _game;
    if (game == null || game.phase == TurnPhase.gameOver) return;
    var limit = turnLimit;
    if (_isNpc(game.currentColor)) {
      limit = _shorter(npcPause, turnLimit);
    } else if (isPawnNext) {
      limit = _shorter(_automaticPause, turnLimit);
    }
    _timer = Timer(
      waitForAnimations ? animation + limit : limit,
      _playAutomatically,
    );
  }

  Duration _shorter(Duration a, Duration b) => a < b ? a : b;

  bool _isNpc(int seat) {
    return _members.any((member) => member.isNpc && member.seat == seat);
  }

  /// Menjalankan giliran NPC, atau giliran pemain yang waktunya habis.
  void _playAutomatically() {
    final game = _game;
    if (game == null || _server == null) return;
    final isNpc = _isNpc(game.currentColor);
    if (game.phase == TurnPhase.rolling) {
      _rollDice(game, isAutomatic: !isNpc);
    } else if (game.phase == TurnPhase.moving) {
      // Pion satu-satunya jalan bukan karena waktu habis.
      final isTimeout = !isNpc && game.movablePawns.length > 1;
      final pawn = isNpc
          ? pickPawnForNpc(game, _random)
          : pickPawnAutomatically(game, _random);
      _movePawn(game, pawn, isAutomatic: isTimeout);
    }
  }

  /// Di lobi kursinya dikosongkan. Saat bermain kursinya tetap ada, dan
  /// gilirannya dijalankan otomatis begitu waktunya habis.
  void _leave(_Member member) {
    member.isOnline = false;
    if (_game == null) _members.remove(member);
    if (_server != null) _broadcastPlayers();
  }

  List<Map<String, Object?>> _playersJson() {
    return [for (final member in _members) member.player.toJson()];
  }

  void _broadcastPlayers() {
    _broadcast({'type': 'players', 'players': _playersJson()});
  }

  void _broadcast(Map<String, Object?> message) {
    for (final member in _members) {
      final socket = member.socket;
      if (socket != null && member.isOnline) _send(socket, message);
    }
  }

  void _send(WebSocket socket, Map<String, Object?> message) {
    if (socket.readyState == WebSocket.open) socket.add(jsonEncode(message));
  }
}
