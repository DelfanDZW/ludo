import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Warna satu pemain: warna utama, latar markas, dan alas pion.
class PlayerColors {
  const PlayerColors(this.name, this.main, this.panel, this.slot);

  final String name;
  final Color main;
  final Color panel;
  final Color slot;
}

/// Nomor warna yang dikirim antar-HP adalah urutan di daftar ini, jadi jangan
/// diacak.
const List<PlayerColors> playerColors = [
  PlayerColors(
    'Merah',
    Color(0xFFE24B4A),
    Color(0xFFFCEBEB),
    Color(0xFFF7C1C1),
  ),
  PlayerColors(
    'Kuning',
    Color(0xFFEF9F27),
    Color(0xFFFAEEDA),
    Color(0xFFFAC775),
  ),
  PlayerColors(
    'Hijau',
    Color(0xFF639922),
    Color(0xFFEAF3DE),
    Color(0xFFC0DD97),
  ),
  PlayerColors(
    'Biru',
    Color(0xFF378ADD),
    Color(0xFFE6F1FB),
    Color(0xFFB5D4F4),
  ),
  PlayerColors(
    'Ungu',
    Color(0xFF534AB7),
    Color(0xFFEEEDFE),
    Color(0xFFCECBF6),
  ),
  PlayerColors(
    'Merah muda',
    Color(0xFFED93B1),
    Color(0xFFFBEAF0),
    Color(0xFFF4C0D1),
  ),
];

const Color backgroundColor = Color(0xFFF7F7F5);
/// Putih untuk petak, lembar, dan teks di atas warna gelap.
const Color cellColor = Color(0xFFFFFFFF);
const Color cellBorderColor = Color(0xFFD1D1D1);
const Color safeStarColor = Color(0xFFB3B3B3);
const Color hubStarColor = Color(0xFFEF9F27);
const Color fieldColor = Color(0xFFF1F1EE);
const Color primaryColor = Color(0xFFD13B3A);
const Color textColor = Color(0xFF2C2C2C);
const Color mutedTextColor = Color(0xFF5E5E5E);
const Color hintTextColor = Color(0xFF6B6B6B);
const Color errorTextColor = Color(0xFFA32D2D);

const String displayFont = 'Fredoka';

const TextStyle bodyStyle = TextStyle(
  color: textColor,
  fontFamily: displayFont,
  fontSize: 16,
  height: 1.4,
  decoration: TextDecoration.none,
);

const TextStyle titleStyle = TextStyle(
  color: textColor,
  fontFamily: displayFont,
  fontSize: 28,
  fontWeight: FontWeight.w700,
  height: 1.2,
  decoration: TextDecoration.none,
);

const TextStyle labelStyle = TextStyle(
  color: mutedTextColor,
  fontFamily: displayFont,
  fontSize: 15,
  fontWeight: FontWeight.w500,
  height: 1.33,
  decoration: TextDecoration.none,
);

const double sheetRadius = 32;

const BorderRadius sheetBorder = BorderRadius.vertical(
  top: Radius.circular(sheetRadius),
);

/// Isinya mengecil sedikit selama ditekan.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.onPressed, required this.child});

  /// Null berarti tidak bereaksi sama sekali.
  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 140),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _start() {
    if (widget.onPressed != null) _press.forward();
  }

  /// Ketukan yang cepat tetap mengecil dulu sampai penuh, baru kembali.
  Future<void> _release() async {
    if (_press.isDismissed) return;
    await _press.forward();
    if (mounted) _press.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onPressed,
      onTapDown: (details) => _start(),
      onTapUp: (details) => _release(),
      onTapCancel: _release,
      child: ScaleTransition(
        scale: _press.drive(Tween<double>(begin: 1, end: 0.94)),
        child: widget.child,
      ),
    );
  }
}

/// Tombol jadi pudar dan tidak bisa ditekan kalau [onPressed] null.
class LudoButton extends StatelessWidget {
  const LudoButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.border,
    this.fontSize = 19,
    this.minHeight = 52,
  });

  final String label;
  final Color background;
  final Color foreground;
  final Color? border;
  final double fontSize;
  final double minHeight;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: isEnabled,
      child: PressScale(
        onPressed: onPressed,
        child: Opacity(
          opacity: isEnabled ? 1 : 0.5,
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              border: Border.all(color: border ?? background, width: 2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  fontFamily: displayFont,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kotak isian teks satu baris.
class LudoTextField extends StatefulWidget {
  const LudoTextField({
    super.key,
    required this.hint,
    required this.controller,
    required this.maxLength,
    this.capitalization = TextCapitalization.none,
    this.letterSpacing = 0,
  });

  final String hint;
  final TextEditingController controller;
  final int maxLength;
  final TextCapitalization capitalization;
  final double letterSpacing;

  @override
  State<LudoTextField> createState() => _LudoTextFieldState();
}

class _LudoTextFieldState extends State<LudoTextField> {
  final FocusNode _focus = FocusNode();
  final GlobalKey<EditableTextState> _editor = GlobalKey<EditableTextState>();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = bodyStyle.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w500,
      letterSpacing: widget.letterSpacing,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _editor.currentState?.requestKeyboard(),
      child: ListenableBuilder(
        listenable: Listenable.merge([_focus, widget.controller]),
        builder: (context, child) {
          return Container(
            height: 52,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: fieldColor,
              border: Border.all(
                color: _focus.hasFocus ? textColor : fieldColor,
                width: 2,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                if (widget.controller.text.isEmpty)
                  Text(
                    widget.hint,
                    maxLines: 1,
                    style: style.copyWith(color: hintTextColor),
                  ),
                EditableText(
                  key: _editor,
                  controller: widget.controller,
                  focusNode: _focus,
                  style: style,
                  cursorColor: textColor,
                  backgroundCursorColor: cellBorderColor,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: widget.capitalization,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(widget.maxLength),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
