import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../ludo_theme.dart';

/// Kode room beserta tombol salinnya.
class RoomCodePanel extends StatelessWidget {
  const RoomCodePanel({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Kode room', style: labelStyle),
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  code,
                  style: titleStyle.copyWith(fontSize: 42, letterSpacing: 1),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _CopyButton(code: code),
          ],
        ),
      ],
    );
  }
}

/// Tulisannya berubah sebentar setelah kode room tersalin.
class _CopyButton extends StatefulWidget {
  const _CopyButton({required this.code});

  final String code;

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  /// Berjalan selama tulisan "Tersalin" tampil.
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.code));
    _timer?.cancel();
    setState(() {
      _timer = Timer(const Duration(seconds: 2), () {
        setState(() => _timer = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCopied = _timer != null;
    // Lebar minimalnya pas untuk "Tersalin", jadi kode room tidak bergeser.
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 104),
      child: LudoButton(
        label: isCopied ? 'Tersalin' : 'Salin',
        background: isCopied ? textColor : fieldColor,
        foreground: isCopied ? cellColor : textColor,
        fontSize: 16,
        minHeight: 48,
        onPressed: _copy,
      ),
    );
  }
}
