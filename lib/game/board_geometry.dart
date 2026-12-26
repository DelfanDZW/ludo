/// Posisi semua petak di papan 4, 5, dan 6 pemain.
///
/// Semua posisi memakai papan berukuran 400 x 400. Tampilan memperbesar atau
/// memperkecilnya sesuai lebar layar HP.
library;

import 'dart:math';
import 'dart:ui' show Offset;

import 'ludo_engine.dart';

typedef _FinishSize = ({double radius, double gap, double inset, double hub});
typedef _BaseSize = ({double gap, double shift});

class BoardGeometry {
  /// [arms] hanya boleh 4, 5, atau 6, sesuai tabel ukuran di bawah.
  BoardGeometry(this.arms)
    : cellSize = _cellSizes[arms]!,
      armAngle = 2 * pi / arms,
      slotRadius = _finishSizes[arms]!.radius,
      _slotGap = _finishSizes[arms]!.gap,
      _slotInset = _finishSizes[arms]!.inset,
      hubRadius = _finishSizes[arms]!.hub,
      _baseGap = _baseSizes[arms]!.gap,
      _baseShift = _baseSizes[arms]!.shift;

  static const double boardSize = 400;

  /// Lebar satu petak. Dengan ukuran ini papannya pas di kotak 400 x 400, dan
  /// tepi tersempitnya masih tersisa sekitar 5.
  static const Map<int, double> _cellSizes = {4: 26, 5: 24, 6: 22.6};

  /// Ukuran di segitiga tengah. `radius` untuk tempat pion, `gap` jarak antar
  /// tempat pion, `inset` jaraknya dari sisi luar segitiga, dan `hub` radius
  /// lingkaran putih di pusat. Makin banyak lengan, segitiganya makin tinggi,
  /// jadi isinya bisa dibuat lebih besar.
  static const Map<int, _FinishSize> _finishSizes = {
    4: (radius: 5.8, gap: 15.0, inset: 10.0, hub: 6.5),
    5: (radius: 6.4, gap: 16.5, inset: 11.0, hub: 9.0),
    6: (radius: 7.0, gap: 18.0, inset: 11.5, hub: 12.0),
  };

  /// Susunan pion di markas. `gap` jarak dari pion tengah ke tiga pion
  /// lainnya, dan `shift` menggeser semuanya menjauhi pusat papan.
  static const Map<int, _BaseSize> _baseSizes = {
    4: (gap: 26.5, shift: 5.0),
    5: (gap: 25.5, shift: 2.5),
    6: (gap: 24.5, shift: 0.0),
  };

  final int arms;
  final double cellSize;
  final double armAngle;
  final double slotRadius;
  final double hubRadius;
  final double _slotGap;
  final double _slotInset;
  final double _baseGap;
  final double _baseShift;

  /// Jarak dari pusat papan ke tepi segitiga tengah.
  late final double apothem = cellSize * 1.5 / tan(armAngle / 2);

  /// Jarak dari pusat papan ke ujung lengan.
  late final double outer = apothem + cellSize * 6;

  /// Tiga rumus ini harus sama dengan yang ada di [LudoGame]. Pengujian akan
  /// gagal kalau salah satunya berubah sendiri.
  int get trackLength => arms * cellsPerArm;
  int get lastTrackStep => trackLength - 2;
  int get finishStep => lastTrackStep + homeColumnLength + 1;

  /// Pusat papan. Papan 5 pemain digeser sedikit supaya terlihat di tengah.
  late final Offset center = _findCenter();

  /// Tempat 4 pion di markas setiap warna.
  late final List<List<Offset>> baseSlots = List.generate(arms, _findBaseSlots);

  /// Tempat 4 pion di segitiga tengah setiap warna.
  late final List<List<Offset>> finishSlots = List.generate(
    arms,
    _findFinishSlots,
  );

  /// Titik tengah petak. Kolom 0-2 dari kiri, baris 0-5 dari pusat.
  Offset cell(int arm, int column, int row) {
    final local = Offset(
      (column - 1) * cellSize,
      -apothem - (row + 0.5) * cellSize,
    );
    return center + rotate(local, arm % arms);
  }

  /// Titik tengah petak jalur umum nomor [index].
  Offset trackCell(int index) {
    final arm = index ~/ cellsPerArm;
    final offset = index % cellsPerArm;
    if (offset <= 4) return cell(arm, 2, 4 - offset);
    if (offset <= 10) return cell(arm + 1, 0, offset - 5);
    if (offset == 11) return cell(arm + 1, 1, 5);
    return cell(arm + 1, 2, 5);
  }

  /// Posisi pion berdasarkan jumlah langkahnya.
  Offset pawnPosition(int color, int pawn, int step) {
    if (step == inBase) return baseSlots[color][pawn];
    if (step <= lastTrackStep) {
      return trackCell((color * cellsPerArm + step) % trackLength);
    }
    if (step < finishStep) {
      return cell(color, 1, homeColumnLength - (step - lastTrackStep));
    }
    return finishSlots[color][pawn];
  }

  /// Sudut segitiga markas, dikecilkan sejauh [inset] dari setiap sisi.
  List<Offset> basePolygon(int color, double inset) {
    final corners = _baseCorners(color);
    final middle = _incenter(corners);
    final factor = 1 - inset / _inradius(corners);
    return [for (final corner in corners) middle + (corner - middle) * factor];
  }

  /// Memutar titik di sekitar pusat, sesuai arah lengan nomor [arm].
  Offset rotate(Offset point, int arm) {
    final angle = arm * armAngle;
    return Offset(
      point.dx * cos(angle) - point.dy * sin(angle),
      point.dx * sin(angle) + point.dy * cos(angle),
    );
  }

  /// Sudut segitiga markas dengan pusat papan di (0, 0). Markas ada di antara
  /// lengan [color] dan lengan berikutnya, dan sudut pertamanya yang paling
  /// dekat ke pusat.
  List<Offset> _localCorners(int color) {
    final half = cellSize * 1.5;
    return [
      rotate(Offset(half, -apothem), color),
      rotate(Offset(half, -outer), color),
      rotate(Offset(-half, -outer), color + 1),
    ];
  }

  List<Offset> _baseCorners(int color) {
    return [for (final corner in _localCorners(color)) center + corner];
  }

  /// Menyamakan ruang kosong di atas dan di bawah papan.
  Offset _findCenter() {
    var top = 0.0;
    var bottom = 0.0;
    for (var color = 0; color < arms; color++) {
      for (final corner in _localCorners(color)) {
        top = min(top, corner.dy);
        bottom = max(bottom, corner.dy);
      }
    }
    return Offset(boardSize / 2, boardSize / 2 - (top + bottom) / 2);
  }

  List<Offset> _findBaseSlots(int color) {
    final corners = _baseCorners(color);
    final middle = _incenter(corners);
    final inner = corners[0];
    final shift = (middle - inner) / (middle - inner).distance * _baseShift;
    final slots = [middle + shift];
    for (var i = 0; i < corners.length; i++) {
      // Markas papan 4 pemain siku-siku di sudut dalamnya, jadi pion di sudut
      // itu ditarik lebih dekat ke tengah.
      final gap = i == 0 && arms == 4 ? 22.0 : _baseGap;
      final direction = (corners[i] - middle) / (corners[i] - middle).distance;
      slots.add(middle + direction * gap + shift);
    }
    return slots;
  }

  /// Tiga tempat berjajar di sisi luar, satu lagi lebih dekat ke pusat.
  List<Offset> _findFinishSlots(int color) {
    final y = -apothem + _slotInset;
    return [
      center + rotate(Offset(-_slotGap, y), color),
      center + rotate(Offset(0, y), color),
      center + rotate(Offset(_slotGap, y), color),
      center + rotate(Offset(0, y + _slotGap), color),
    ];
  }

  /// Titik yang jaraknya sama ke ketiga sisi segitiga [t].
  Offset _incenter(List<Offset> t) {
    final a = (t[1] - t[2]).distance;
    final b = (t[0] - t[2]).distance;
    final c = (t[0] - t[1]).distance;
    return (t[0] * a + t[1] * b + t[2] * c) / (a + b + c);
  }

  /// Jarak dari [_incenter] ke sisi segitiga.
  double _inradius(List<Offset> t) {
    final a = (t[1] - t[2]).distance;
    final b = (t[0] - t[2]).distance;
    final c = (t[0] - t[1]).distance;
    final s = (a + b + c) / 2;
    return sqrt((s - a) * (s - b) * (s - c) / s);
  }
}
