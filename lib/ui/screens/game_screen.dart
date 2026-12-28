import 'dart:collection';
import 'dart:math';

import 'package:flutter/widgets.dart';

import '../../game/board_geometry.dart';
import '../../game/ludo_engine.dart';
import '../../net/protocol.dart';
import '../../net/room_client.dart';
import '../board_painters.dart';
import '../ludo_theme.dart';

/// Pion yang sedang bergerak dari satu petak ke petak lain.
class _Travel {
  const _Travel(this.seat, this.pawn, this.from, this.to);

  final int seat;
  final int pawn;
  final Offset from;
  final Offset to;
}

/// Layar permainan. Setiap pemain melihat papan yang sama di HP masing-masing.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.client, required this.onExit});

  final RoomClient client;
  final VoidCallback onExit;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  /// Jarak sentuh ke pion dalam dp, jadi area sentuhnya 72 x 72 dp.
  static const double _touchRadius = 36;

  late final BoardGeometry _geometry;
  late final List<PlayerColors> _colors;
  late final AnimationController _moveController;
  late final AnimationController _diceController;

  /// Sisa waktu giliran: 0 berarti penuh, 1 berarti habis.
  late final AnimationController _clock;

  /// Keadaan papan yang sedang ditampilkan. Isinya menyusul kiriman host,
  /// karena setiap kejadian dianimasikan satu per satu.
  late GameSnapshot _shown;

  /// Langkah pion yang sedang terlihat, naik satu per satu selama animasi.
  late List<List<int>> _steps;
  final Queue<GameEvent> _events = Queue<GameEvent>();

  int? _shownDice;
  String? _message;
  bool _busy = false;

  /// True setelah mengirim permintaan, sampai jawaban host tiba.
  bool _waiting = false;
  bool _confirmExit = false;
  _Travel? _travel;

  RoomClient get _client => widget.client;
  int? get _mySeat => _client.me?.seat;

  bool get _isMyTurn => _shown.turn == _mySeat && !_busy && !_waiting;

  @override
  void initState() {
    super.initState();
    _shown = _client.game!;
    _steps = [
      for (final steps in _shown.pawns) [...steps],
    ];
    _shownDice = _shown.lastRoll;
    _geometry = BoardGeometry(_shown.arms);
    _colors = _seatColors();
    _moveController = AnimationController(vsync: this, duration: stepDuration);
    _diceController = AnimationController(vsync: this, duration: diceDuration);
    _clock = AnimationController(vsync: this, duration: _client.turnLimit);
    if (_shown.phase != TurnPhase.gameOver) _clock.forward();
    _client.onEvent = _enqueue;
  }

  @override
  void dispose() {
    // Layar permainan berikutnya mungkin sudah lebih dulu mengisinya.
    if (_client.onEvent == _enqueue) _client.onEvent = null;
    _moveController.dispose();
    _diceController.dispose();
    _clock.dispose();
    super.dispose();
  }

  /// Warna setiap lengan. Lengan kosong memakai warna yang belum dipilih.
  List<PlayerColors> _seatColors() {
    final taken = <int, int>{
      for (final player in _client.players)
        if (player.seat != null) player.seat!: player.color,
    };
    final unused = [
      for (var color = 0; color < playerColors.length; color++)
        if (!taken.containsValue(color)) color,
    ];
    return [
      for (var seat = 0; seat < _shown.arms; seat++)
        playerColors[taken[seat] ?? unused.removeAt(0)],
    ];
  }

  RoomPlayer? _playerAt(int seat) {
    for (final player in _client.players) {
      if (player.seat == seat) return player;
    }
    return null;
  }

  /// [me] dipakai untuk pemain di HP ini. Di tengah kalimat, isi 'kamu'.
  String _nameOf(int seat, {String me = 'Kamu'}) {
    if (seat == _mySeat) return me;
    return _playerAt(seat)?.name ?? 'Pemain';
  }

  void _enqueue(GameEvent event) {
    _events.add(event);
    if (!_busy) _playEvents();
  }

  /// Kejadian dari host dianimasikan satu per satu sesuai urutan datangnya.
  Future<void> _playEvents() async {
    setState(() {
      _busy = true;
      _waiting = false;
    });
    _clock.reset();
    var isPawnAutomatic = false;
    while (_events.isNotEmpty) {
      final event = _events.removeFirst();
      final move = event.move;
      final isDone = move == null
          ? await _showRoll(event)
          : await _showMove(event, move);
      if (!isDone) return;
      isPawnAutomatic = event.isAutomatic && move == null;
    }
    setState(() => _busy = false);
    if (_shown.phase == TurnPhase.gameOver) return;
    if (isPawnAutomatic && _shown.phase == TurnPhase.moving) {
      // Host langsung menjalankan pion acak, jadi waktunya tidak diulang.
      _clock.value = 1;
    } else if (_shown.movable.length != 1) {
      // Pion satu-satunya langsung dijalankan host, jadi tanpa hitungan waktu.
      _clock.forward(from: 0);
    }
  }

  /// Menjalankan animasi sampai selesai. Hasilnya false kalau layar ditutup.
  Future<bool> _play(AnimationController controller) async {
    try {
      await controller.forward(from: 0).orCancel;
    } on TickerCanceled {
      return false;
    }
    return mounted;
  }

  Future<bool> _showRoll(GameEvent event) async {
    final value = event.after.lastRoll;
    final name = _nameOf(event.seat);
    final intro = event.isAutomatic ? 'Waktu habis! ' : '';
    setState(() {
      _message = null;
      _shownDice = value;
    });
    if (!await _play(_diceController)) return false;
    setState(() {
      _shown = event.after;
      if (_shown.phase == TurnPhase.moving) {
        if (_shown.movable.length == 1) {
          _message = '$intro$name dapat $value, pionnya jalan otomatis.';
        } else if (event.isAutomatic) {
          _message = '$intro$name dapat $value, pionnya dipilih acak.';
        } else if (event.seat == _mySeat) {
          _message = 'Pilih pion yang dilingkari.';
        } else {
          _message = '$name dapat $value, lagi pilih pion.';
        }
      } else if (value == 6) {
        _message = '$intro$name dapat 6, tapi belum bisa jalan. Lempar lagi.';
      } else {
        _message = '$intro$name dapat $value, belum bisa jalan.';
      }
    });
    return true;
  }

  /// Pionnya sampai dulu, baru pion yang dimakan pulang.
  Future<bool> _showMove(GameEvent event, MoveResult move) async {
    setState(() => _message = null);
    for (var step = move.from; step < move.to; step++) {
      if (!await _slide(event.seat, move.pawn, step + 1, stepDuration)) {
        return false;
      }
    }
    for (final other in move.captured) {
      if (!await _slide(other.color, other.pawn, inBase, returnDuration)) {
        return false;
      }
    }
    setState(() {
      _shown = event.after;
      _steps = [
        for (final steps in _shown.pawns) [...steps],
      ];
      _message = _describe(event, move);
    });
    return true;
  }

  /// Menggeser satu pion dari posisi yang tampil ke langkah [toStep].
  Future<bool> _slide(int seat, int pawn, int toStep, Duration time) async {
    final from = _geometry.pawnPosition(seat, pawn, _steps[seat][pawn]);
    final to = _geometry.pawnPosition(seat, pawn, toStep);
    setState(() {
      _steps[seat][pawn] = toStep;
      _travel = _Travel(seat, pawn, from, to);
    });
    _moveController.duration = time;
    if (!await _play(_moveController)) return false;
    setState(() => _travel = null);
    return true;
  }

  String? _describe(GameEvent event, MoveResult move) {
    final name = _nameOf(event.seat);
    final owner = _nameOf(event.seat, me: 'kamu');
    final place = event.after.ranking.indexOf(event.seat) + 1;
    if (event.after.phase == TurnPhase.gameOver) return null;
    if (place > 0) return '$name selesai di peringkat $place!';
    if (move.captured.isNotEmpty) return '$name makan pion! Lempar lagi.';
    if (move.reachedFinish) return 'Pion $owner masuk finish! Lempar lagi.';
    if (move.extraRoll) return '$name dapat 6. Lempar lagi.';
    if (event.isAutomatic) return 'Waktu habis! Pion $owner dipilih acak.';
    return null;
  }

  void _roll() {
    if (!_isMyTurn || _shown.phase != TurnPhase.rolling) return;
    setState(() {
      _waiting = true;
      _confirmExit = false;
    });
    _client.roll();
  }

  /// Memilih pion terdekat dari titik yang disentuh.
  void _tapBoard(Offset position, double side) {
    if (_confirmExit) setState(() => _confirmExit = false);
    final scale = side / BoardGeometry.boardSize;
    final point = position / scale;
    var nearest = _touchRadius / scale;
    int? chosen;
    for (final view in _pawnViews()) {
      if (!view.movable) continue;
      final distance = (view.position - point).distance;
      if (distance <= nearest) {
        nearest = distance;
        chosen = view.pawn;
      }
    }
    if (chosen == null) return;
    setState(() => _waiting = true);
    _client.move(chosen);
  }

  /// Perlu dua ketukan supaya tidak keluar karena salah sentuh.
  void _tapExit() {
    if (_confirmExit || _shown.phase == TurnPhase.gameOver) {
      widget.onExit();
    } else {
      setState(() => _confirmExit = true);
    }
  }

  /// Pion yang menumpuk dikecilkan dan digeser supaya semuanya kelihatan. Yang
  /// sedang bergerak digambar terakhir, jadi selalu di atas.
  List<PawnView> _pawnViews() {
    final travel = _travel;
    final movable = _isMyTurn ? _shown.movable : const <int>[];
    final cells = <Offset, List<(int, int)>>{};
    for (var seat = 0; seat < _steps.length; seat++) {
      for (var pawn = 0; pawn < _steps[seat].length; pawn++) {
        if (travel?.seat == seat && travel?.pawn == pawn) continue;
        final step = _steps[seat][pawn];
        final position = _geometry.pawnPosition(seat, pawn, step);
        cells.putIfAbsent(position, () => []).add((seat, pawn));
      }
    }

    final views = <PawnView>[];
    cells.forEach((position, pawns) {
      for (var i = 0; i < pawns.length; i++) {
        final (seat, pawn) = pawns[i];
        final isFinished = _steps[seat][pawn] == _geometry.finishStep;
        final isStacked = pawns.length > 1;
        final shift = isStacked
            ? Offset.fromDirection(
                2 * pi * i / pawns.length + pi,
                _geometry.cellSize * 0.24,
              )
            : Offset.zero;
        views.add(
          PawnView(
            seat: seat,
            pawn: pawn,
            position: position + shift,
            scale: isFinished || isStacked ? 0.65 : 1,
            movable: seat == _mySeat && movable.contains(pawn),
          ),
        );
      }
    });
    views.sort((a, b) => a.position.dy.compareTo(b.position.dy));

    if (travel != null) {
      // Pelan saat lepas dan saat mendarat, dan sedikit membesar di udara.
      final time = Curves.easeInOut.transform(_moveController.value);
      final height = sin(pi * time);
      final hop = Offset(0, -8 * height);
      views.add(
        PawnView(
          seat: travel.seat,
          pawn: travel.pawn,
          position: Offset.lerp(travel.from, travel.to, time)! + hop,
          scale: 1 + 0.12 * height,
          movable: false,
        ),
      );
    }
    return views;
  }

  @override
  Widget build(BuildContext context) {
    final isOver = _shown.phase == TurnPhase.gameOver && !_busy;
    final top = MediaQuery.paddingOf(context).top;
    // HP yang pendek memakai ukuran lebih ringkas supaya papannya tetap besar.
    final isCompact = MediaQuery.sizeOf(context).height < 720;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, top + 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text('Ludo', style: titleStyle.copyWith(fontSize: 32)),
              ),
              LudoButton(
                label: _confirmExit ? 'Yakin keluar?' : 'Keluar',
                background: _confirmExit ? primaryColor : cellColor,
                foreground: _confirmExit ? cellColor : textColor,
                fontSize: 16,
                minHeight: 48,
                onPressed: _tapExit,
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _buildBoard(isOver ? null : _shown.turn),
          ),
        ),
        if (isOver)
          _buildRanking()
        else ...[
          _buildNames(isCompact),
          _buildTurn(isCompact),
        ],
      ],
    );
  }

  /// [RepaintBoundary] menjaga papan tidak ikut digambar ulang bersama pion.
  Widget _buildBoard(int? activeSeat) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        return Center(
          child: GestureDetector(
            key: const Key('papan'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _tapBoard(details.localPosition, side),
            child: SizedBox.square(
              dimension: side,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: BoardPainter(
                        _geometry,
                        _colors,
                        activeSeat: activeSeat,
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _moveController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: PawnPainter(_pawnViews(), _colors),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNames(bool isCompact) {
    final players = [
      for (final player in _client.players)
        if (player.seat != null) player,
    ]..sort((a, b) => a.seat!.compareTo(b.seat!));
    final columns = players.length == 2 || players.length == 4 ? 2 : 3;
    final gap = isCompact ? 6.0 : 8.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, gap, 16, isCompact ? 10 : 20),
      child: Column(
        children: [
          for (var first = 0; first < players.length; first += columns)
            Padding(
              padding: EdgeInsets.only(top: first == 0 ? 0 : gap),
              child: Row(
                children: [
                  for (var i = first; i < first + columns; i++) ...[
                    if (i > first) const SizedBox(width: 8),
                    Expanded(
                      child: i < players.length
                          ? _buildName(players[i].seat!, isCompact)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildName(int seat, bool isCompact) {
    final colors = _colors[seat];
    final isActive = seat == _shown.turn;
    return Container(
      key: Key('nama-$seat'),
      height: isCompact ? 36 : 44,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isActive ? textColor : colors.panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          PawnIcon(
            size: isCompact ? 24 : 28,
            color: colors.main,
            background: colors.slot,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _nameOf(seat),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: bodyStyle.copyWith(
                color: isActive ? cellColor : textColor,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Panel giliran: sisa waktu, dadu, dan keterangan.
  Widget _buildTurn(bool isCompact) {
    final canRoll = _isMyTurn && _shown.phase == TurnPhase.rolling;
    final colors = _colors[_shown.turn];
    final player = _playerAt(_shown.turn);
    final isOnline = player?.isOnline ?? true;
    final isNpc = player?.isNpc ?? false;
    final hint = canRoll ? 'Ketuk dadunya.' : '';
    final bottom = MediaQuery.paddingOf(context).bottom;
    final space = isCompact ? 14.0 : 22.0;
    return Container(
      padding: EdgeInsets.fromLTRB(24, space, 24, space + bottom),
      decoration: BoxDecoration(color: colors.panel, borderRadius: sheetBorder),
      child: Column(
        children: [
          // NPC langsung bermain, jadi tidak memakai hitungan waktu.
          Opacity(opacity: isNpc ? 0 : 1, child: _buildClock(colors.main)),
          SizedBox(height: isCompact ? 10 : 20),
          Row(
            children: [
              _buildDice(isCompact ? 68 : 88, colors.main, canRoll),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Giliran ${_nameOf(_shown.turn, me: 'kamu')}',
                        style: titleStyle.copyWith(
                          fontSize: isCompact ? 22 : 28,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isOnline
                          ? _message ?? hint
                          : 'Lagi terputus, jadi jalan otomatis.',
                      maxLines: isCompact ? 2 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: bodyStyle.copyWith(
                        color: mutedTextColor,
                        fontSize: isCompact ? 15 : 17,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClock(Color color) {
    final limit = _client.turnLimit.inMilliseconds / 1000;
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, child) {
        final left = 1 - _clock.value;
        final seconds = (left * limit).ceil();
        return Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 12,
                  child: ColoredBox(
                    color: cellColor,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: left,
                        heightFactor: 1,
                        child: ColoredBox(color: color),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 32,
              child: Text(
                '$seconds',
                key: const Key('waktu'),
                textAlign: TextAlign.right,
                style: titleStyle.copyWith(
                  color: seconds <= 5 ? errorTextColor : textColor,
                  fontSize: 20,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDice(double size, Color color, bool canRoll) {
    return Semantics(
      button: true,
      enabled: canRoll,
      label: 'Lempar dadu',
      child: PressScale(
        key: const Key('dadu'),
        onPressed: canRoll ? _roll : null,
        child: SizedBox.square(
          dimension: size,
          child: AnimatedBuilder(
            animation: _diceController,
            builder: (context, child) {
              final time = _diceController.value;
              final isRolling = _diceController.isAnimating;
              // Putarannya melambat, dan angka aslinya sudah terlihat sesaat
              // sebelum dadu berhenti.
              final spin = Curves.easeOutCubic.transform(time);
              return Transform.rotate(
                angle: isRolling ? spin * 2 * pi : 0,
                child: Transform.scale(
                  scale: isRolling ? 1 + 0.1 * sin(pi * time) : 1,
                  child: CustomPaint(
                    painter: DicePainter(
                      value: isRolling && time < 0.6
                          ? (spin * 14).floor() * 5 % 6 + 1
                          : _shownDice,
                      color: color,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Peringkat akhir. Kalau layarnya pendek, daftarnya bisa digulir.
  Widget _buildRanking() {
    final ranking = _shown.ranking;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.6,
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: cellColor,
          borderRadius: sheetBorder,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Permainan selesai',
                      textAlign: TextAlign.center,
                      style: titleStyle,
                    ),
                    const SizedBox(height: 14),
                    for (var i = 0; i < ranking.length; i++)
                      _buildPlace(i + 1, ranking[i]),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, 14, 24, 24 + bottom),
              child: _client.me?.isHost ?? false
                  ? LudoButton(
                      label: 'Main lagi',
                      background: primaryColor,
                      foreground: cellColor,
                      onPressed: _client.playAgain,
                    )
                  : const Text(
                      'Mau main lagi? Tunggu host, ya.',
                      textAlign: TextAlign.center,
                      style: labelStyle,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlace(int place, int seat) {
    final colors = _colors[seat];
    final isWinner = place == 1;
    final style = bodyStyle.copyWith(
      fontSize: isWinner ? 22 : 18,
      fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
    );
    return Container(
      constraints: BoxConstraints(minHeight: isWinner ? 68 : 46),
      margin: EdgeInsets.only(bottom: isWinner ? 6 : 2),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: isWinner ? colors.panel : cellColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          SizedBox(width: 20, child: Text('$place', style: style)),
          const SizedBox(width: 12),
          PawnIcon(
            size: isWinner ? 46 : 34,
            color: colors.main,
            background: colors.slot,
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(_nameOf(seat), style: style)),
          if (isWinner)
            const SizedBox.square(
              dimension: 32,
              child: CustomPaint(painter: StarPainter(hubStarColor)),
            ),
        ],
      ),
    );
  }
}
