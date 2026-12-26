import 'dart:math';

import 'package:flutter/widgets.dart';

import '../game/board_geometry.dart';
import 'ludo_theme.dart';

Paint _fill(Color color) => Paint()..color = color;

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round;

Path _polygon(List<Offset> points) => Path()..addPolygon(points, true);

/// Menggambar segi banyak dengan sudut yang membulat.
///
/// Sudutnya membulat karena garis tepi setebal [round], jadi bentuknya ikut
/// melebar setengah dari angka itu.
void _drawRounded(
  Canvas canvas,
  List<Offset> points,
  Color color,
  double round,
) {
  final path = _polygon(points);
  canvas.drawPath(path, _fill(color));
  canvas.drawPath(path, _stroke(color, round));
}

/// Bintang bersudut lima, diputar sejauh [turn] radian. Lekukannya 0.48 dari
/// radius supaya gemuk; bintang yang lancip sekitar 0.38.
List<Offset> _star(Offset middle, double radius, double turn) {
  return [
    for (var i = 0; i < 10; i++)
      middle +
          Offset.fromDirection(
            turn - pi / 2 + i * pi / 5,
            i.isEven ? radius : radius * 0.48,
          ),
  ];
}

/// Papan tanpa pion. Papan hanya digambar ulang kalau bentuk atau warnanya
/// berubah.
class BoardPainter extends CustomPainter {
  const BoardPainter(this.geometry, this.colors, {this.activeSeat});

  final BoardGeometry geometry;

  final List<PlayerColors> colors;

  /// Pemain yang sedang jalan. Markasnya diberi garis tepi gelap.
  final int? activeSeat;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / BoardGeometry.boardSize);
    for (var arm = 0; arm < geometry.arms; arm++) {
      _drawArm(canvas, arm);
      _drawFinish(canvas, arm);
      _drawBase(canvas, arm);
    }
    canvas.drawCircle(geometry.center, geometry.hubRadius, _fill(cellColor));
    _drawRounded(
      canvas,
      _star(geometry.center, geometry.hubRadius * 0.62, 0),
      hubStarColor,
      1.2,
    );
  }

  void _drawArm(Canvas canvas, int arm) {
    final own = colors[arm];
    final turn = arm * geometry.armAngle;
    // Dikurangi 2 supaya ada celah antarpetak.
    final side = geometry.cellSize - 2;
    for (var row = 0; row < 6; row++) {
      for (var column = 0; column < 3; column++) {
        final isStart = column == 2 && row == 4;
        final isOwn = isStart || (column == 1 && row < 5);
        final middle = geometry.cell(arm, column, row);
        final shape = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: side, height: side),
          const Radius.circular(4),
        );
        canvas.save();
        canvas.translate(middle.dx, middle.dy);
        canvas.rotate(turn);
        canvas.drawRRect(shape, _fill(isOwn ? own.main : cellColor));
        canvas.drawRRect(
          shape,
          _stroke(isOwn ? own.main : cellBorderColor, 1),
        );
        canvas.restore();
        if (isStart) {
          _drawRounded(canvas, _star(middle, 6, turn), cellColor, 1.5);
        }
        if (column == 0 && row == 3) {
          _drawRounded(canvas, _star(middle, 6, turn), safeStarColor, 1.5);
        }
      }
    }
  }

  void _drawFinish(Canvas canvas, int arm) {
    // Jarak dari garis batas, supaya segitiga yang bersebelahan tidak menempel.
    const gap = 2.6;
    final color = colors[arm].main;
    final half = geometry.armAngle / 2;
    final tip = gap / sin(half);
    final edge = geometry.apothem - gap;
    final width = (edge - tip) * tan(half);
    final corners = [
      Offset(0, -tip),
      Offset(-width, -edge),
      Offset(width, -edge),
    ];
    _drawRounded(
      canvas,
      [for (final p in corners) geometry.center + geometry.rotate(p, arm)],
      color,
      3,
    );
    for (final slot in geometry.finishSlots[arm]) {
      canvas.drawCircle(slot, geometry.slotRadius, _fill(cellColor));
      _drawRounded(
        canvas,
        _star(slot, geometry.slotRadius * 0.5, arm * geometry.armAngle),
        color,
        0.8,
      );
    }
  }

  void _drawBase(Canvas canvas, int arm) {
    final own = colors[arm];
    final isActive = arm == activeSeat;
    final outline = geometry.basePolygon(arm, 8);
    // Garis gelapnya tertutup garis warna, jadi yang terlihat hanya 3.5.
    if (isActive) _drawRounded(canvas, outline, textColor, 17);
    _drawRounded(canvas, outline, own.main, 10);
    // Bagian dalam dimulai 5 dari tepi garis warna. Itulah tebal bingkainya.
    _drawRounded(
      canvas,
      geometry.basePolygon(arm, 11.5),
      isActive ? own.slot : own.panel,
      7,
    );
    final slotPaint = _fill(isActive ? cellColor : own.slot);
    for (final slot in geometry.baseSlots[arm]) {
      // Diturunkan sedikit supaya pion terlihat berdiri di atasnya.
      canvas.drawCircle(slot + const Offset(0, 1), 10.5, slotPaint);
    }
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) {
    return oldDelegate.geometry != geometry ||
        oldDelegate.colors != colors ||
        oldDelegate.activeSeat != activeSeat;
  }
}

/// Satu pion yang siap digambar.
class PawnView {
  const PawnView({
    required this.seat,
    required this.pawn,
    required this.position,
    required this.scale,
    required this.movable,
  });

  final int seat;
  final int pawn;

  /// Letaknya di papan 400 x 400.
  final Offset position;
  final double scale;

  /// Pion ini boleh dijalankan, jadi diberi tanda lingkaran.
  final bool movable;
}

/// Dipisah dari [BoardPainter] karena pion digambar ulang di setiap gerakan,
/// sedangkan papannya tidak.
class PawnPainter extends CustomPainter {
  const PawnPainter(this.pawns, this.colors);

  final List<PawnView> pawns;
  final List<PlayerColors> colors;

  /// Bentuk pion di sekitar titik (0, 0). Lebarnya 12, dan tingginya dari
  /// -10.8 di puncak kepala sampai 6.6 di alas.
  static final Path body = Path()
    ..moveTo(-6, 5.6)
    ..quadraticBezierTo(-6, 2.8, -3.8, 2)
    ..quadraticBezierTo(-1.6, -1, -1.7, -4.5)
    ..lineTo(1.7, -4.5)
    ..quadraticBezierTo(1.6, -1, 3.8, 2)
    ..quadraticBezierTo(6, 2.8, 6, 5.6)
    ..quadraticBezierTo(0, 7.6, -6, 5.6)
    ..close();

  static const Offset head = Offset(0, -6.8);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / BoardGeometry.boardSize);
    for (final view in pawns) {
      final color = colors[view.seat].main;
      canvas.save();
      canvas.translate(view.position.dx, view.position.dy - view.scale);
      canvas.scale(view.scale * 1.15);
      if (view.movable) {
        canvas.drawCircle(const Offset(0, -1), 12, _fill(cellColor));
        canvas.drawCircle(const Offset(0, -1), 12, _stroke(textColor, 1.8));
      }
      // Garis putih memisahkan pion dari petak yang warnanya sama.
      canvas.drawPath(body, _stroke(cellColor, 2.4));
      canvas.drawCircle(head, 4, _stroke(cellColor, 2.4));
      canvas.drawPath(body, _fill(color));
      canvas.drawCircle(head, 4, _fill(color));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PawnPainter oldDelegate) => true;
}

/// Satu pion di atas alas bulat, untuk daftar pemain.
class PawnIcon extends StatelessWidget {
  const PawnIcon({
    super.key,
    required this.size,
    required this.color,
    required this.background,
  });

  final double size;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _PawnIconPainter(color, background)),
    );
  }
}

class _PawnIconPainter extends CustomPainter {
  const _PawnIconPainter(this.color, this.background);

  final Color color;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    // Lingkaran alasnya bergaris tengah 26, dihitung dengan satuan pion.
    canvas.scale(size.width / 26);
    canvas.drawCircle(Offset.zero, 13, _fill(background));
    canvas.translate(0, 1.1);
    canvas.drawPath(PawnPainter.body, _fill(color));
    canvas.drawCircle(PawnPainter.head, 4, _fill(color));
  }

  @override
  bool shouldRepaint(_PawnIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.background != background;
  }
}

class StarPainter extends CustomPainter {
  const StarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide * 0.4;
    _drawRounded(
      canvas,
      _star(size.center(Offset.zero), radius, 0),
      color,
      radius * 0.2,
    );
  }

  @override
  bool shouldRepaint(StarPainter oldDelegate) => oldDelegate.color != color;
}

class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final border = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          Radius.circular(radius),
        ),
      );
    final paint = _stroke(color, 2);
    for (final metric in border.computeMetrics()) {
      // Garis sepanjang 6, lalu celah 5.
      for (var start = 0.0; start < metric.length; start += 11) {
        canvas.drawPath(metric.extractPath(start, start + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}

/// Papan 6 pemain yang diperbesar dan terpotong tepi layar.
class BoardPicturePainter extends CustomPainter {
  const BoardPicturePainter({required this.middle});

  /// Letak pusat papan, dari 0 (atas) sampai 1 (bawah).
  final double middle;

  /// Lebar papan dibanding lebar layar. Dibuat lebih dari 1 supaya lengannya
  /// terpotong tepi layar.
  static const double _zoom = 1.5;

  static final BoardGeometry _geometry = BoardGeometry(6);

  static final List<PawnView> _pawns = [
    for (var seat = 0; seat < 6; seat++)
      for (var pawn = 0; pawn < 4; pawn++)
        PawnView(
          seat: seat,
          pawn: pawn,
          position: _geometry.baseSlots[seat][pawn],
          scale: 1,
          movable: false,
        ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width * _zoom;
    final board = Size.square(side);
    canvas.save();
    // Papan dilanjutkan sedikit ke belakang sudut bulat lembar putih.
    canvas.clipRect(
      Rect.fromLTRB(0, 0, size.width, size.height + sheetRadius),
    );
    canvas.translate((size.width - side) / 2, size.height * middle - side / 2);
    canvas.save();
    BoardPainter(_geometry, playerColors).paint(canvas, board);
    canvas.restore();
    canvas.save();
    PawnPainter(_pawns, playerColors).paint(canvas, board);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(BoardPicturePainter oldDelegate) {
    return oldDelegate.middle != middle;
  }
}

/// Mata dadu 1 sampai 6. Dadu kosong digambar kalau [value] null.
class DicePainter extends CustomPainter {
  const DicePainter({required this.value, required this.color});

  final int? value;
  final Color color;

  /// -1, 0, dan 1 berarti kiri/atas, tengah, dan kanan/bawah.
  static const Map<int, List<Offset>> _dots = {
    1: [Offset(0, 0)],
    2: [Offset(-1, -1), Offset(1, 1)],
    3: [Offset(-1, -1), Offset(0, 0), Offset(1, 1)],
    4: [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1)],
    5: [
      Offset(-1, -1),
      Offset(1, -1),
      Offset(0, 0),
      Offset(-1, 1),
      Offset(1, 1),
    ],
    6: [
      Offset(-1, -1),
      Offset(1, -1),
      Offset(-1, 0),
      Offset(1, 0),
      Offset(-1, 1),
      Offset(1, 1),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final shape = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: side - 4,
        height: side - 4,
      ),
      Radius.circular(side * 0.2),
    );
    canvas.drawRRect(shape, _fill(cellColor));
    canvas.drawRRect(shape, _stroke(color, 3));
    for (final dot in _dots[value] ?? const <Offset>[]) {
      canvas.drawCircle(
        size.center(dot * (side * 0.24)),
        side * 0.08,
        _fill(textColor),
      );
    }
  }

  @override
  bool shouldRepaint(DicePainter oldDelegate) {
    return oldDelegate.value != value || oldDelegate.color != color;
  }
}
