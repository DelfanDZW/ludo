import 'package:flutter/widgets.dart';

import '../board_painters.dart';
import '../ludo_theme.dart';

/// Kerangka halaman: gambar papan di atas, lembar putih berisi [child] di
/// bawahnya.
class SheetPage extends StatelessWidget {
  const SheetPage({
    super.key,
    required this.pictureMiddle,
    required this.child,
    this.headerHeight,
    this.headerAction,
    this.footer,
  });

  /// Diteruskan ke [BoardPicturePainter.middle].
  final double pictureMiddle;

  /// Tinggi gambar di bawah status bar. Lembarnya mengisi sisa layar dan
  /// [child] bisa digulir. Kalau null, tinggi lembar mengikuti isinya, gambar
  /// mengisi sisanya, dan seluruh halaman bisa digulir.
  final double? headerHeight;

  /// Tombol di pojok kanan atas gambar.
  final Widget? headerAction;

  final Widget child;

  /// Selalu terlihat di bawah [child] kalau [headerHeight] diisi.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final height = headerHeight;
    if (height == null) {
      return CustomScrollView(
        physics: const ClampingScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 170),
                    child: _buildHeader(padding.top),
                  ),
                ),
                _buildSheet([
                  _buildBody(padding.bottom),
                  ?_buildFooter(padding.bottom),
                ]),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: padding.top + height,
          child: _buildHeader(padding.top),
        ),
        Expanded(
          child: _buildSheet([
            Expanded(
              child: SingleChildScrollView(child: _buildBody(padding.bottom)),
            ),
            ?_buildFooter(padding.bottom),
          ]),
        ),
      ],
    );
  }

  Widget _buildHeader(double top) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: BoardPicturePainter(middle: pictureMiddle),
          ),
        ),
        if (headerAction != null)
          Positioned(top: top + 8, right: 16, child: headerAction!),
      ],
    );
  }

  Widget _buildSheet(List<Widget> children) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: cellColor,
        borderRadius: sheetBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildBody(double bottom) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        28,
        24,
        28,
        footer == null ? 24 + bottom : 16,
      ),
      child: child,
    );
  }

  Widget? _buildFooter(double bottom) {
    if (footer == null) return null;
    return Padding(
      padding: EdgeInsets.fromLTRB(28, 0, 28, 24 + bottom),
      child: footer,
    );
  }
}
