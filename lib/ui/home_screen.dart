import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../net/protocol.dart';
import 'board_painters.dart';
import 'ludo_theme.dart';

const Color _dividerColor = Color(0xFFDEDEDA);

/// Layar pertama: membuat room atau bergabung dengan kode.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.isLoading,
    required this.message,
    required this.onCreate,
    required this.onJoin,
  });

  final bool isLoading;

  /// Pesan kesalahan terakhir, atau null kalau tidak ada.
  final String? message;
  final void Function(String name) onCreate;
  final void Function(String name, String code) onJoin;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _code = TextEditingController();

  /// Isian yang belum lengkap. Pesan ini hilang saat pemain mulai mengetik.
  String? _problem;

  @override
  void initState() {
    super.initState();
    _name.addListener(_clearProblem);
    _code.addListener(_clearProblem);
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  void _clearProblem() {
    if (_problem != null) setState(() => _problem = null);
  }

  void _create() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _problem = 'Isi nama kamu dulu.');
    } else {
      widget.onCreate(name);
    }
  }

  void _join() {
    final name = _name.text.trim();
    final code = _code.text.trim();
    if (name.isEmpty) {
      setState(() => _problem = 'Isi nama kamu dulu.');
    } else if (code.isEmpty) {
      setState(() => _problem = 'Isi kode room dari temanmu dulu.');
    } else {
      widget.onJoin(name, code);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted || text.isEmpty) return;
    _code.text = text.length > 8 ? text.substring(0, 8) : text;
  }

  @override
  Widget build(BuildContext context) {
    // Lembar isian menempel di bawah. Kalau layarnya pendek atau keyboard
    // terbuka, seluruh isi layar bisa digulir.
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
                  child: const RepaintBoundary(
                    child: CustomPaint(
                      painter: BoardPicturePainter(middle: 0.4),
                    ),
                  ),
                ),
              ),
              _buildSheet(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSheet(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final isReady = !widget.isLoading;
    return Container(
      padding: EdgeInsets.fromLTRB(28, 24, 28, 24 + bottom),
      decoration: const BoxDecoration(
        color: cellColor,
        borderRadius: sheetBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Ludo',
            textAlign: TextAlign.center,
            style: titleStyle.copyWith(fontSize: 52, height: 1.1),
          ),
          const SizedBox(height: 14),
          const Text('Nama kamu', style: labelStyle),
          const SizedBox(height: 6),
          LudoTextField(
            key: const Key('nama'),
            hint: 'Maksimal $maxNameLength huruf',
            controller: _name,
            maxLength: maxNameLength,
            capitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 14),
          LudoButton(
            label: 'Buat room',
            background: primaryColor,
            foreground: cellColor,
            onPressed: isReady ? _create : null,
          ),
          const SizedBox(height: 20),
          Stack(
            alignment: Alignment.center,
            children: [
              const SizedBox(
                width: double.infinity,
                height: 1,
                child: ColoredBox(color: _dividerColor),
              ),
              ColoredBox(
                color: cellColor,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'atau gabung ke room teman',
                    textAlign: TextAlign.center,
                    style: labelStyle.copyWith(fontWeight: FontWeight.w400),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Kode room', style: labelStyle),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: LudoTextField(
                  key: const Key('kode'),
                  hint: 'CHJ-PCSS',
                  controller: _code,
                  maxLength: 8,
                  capitalization: TextCapitalization.characters,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(width: 8),
              LudoButton(
                label: 'Tempel',
                background: fieldColor,
                foreground: textColor,
                fontSize: 16,
                onPressed: _paste,
              ),
            ],
          ),
          const SizedBox(height: 14),
          LudoButton(
            label: 'Gabung',
            background: cellColor,
            foreground: textColor,
            border: textColor,
            onPressed: isReady ? _join : null,
          ),
          _buildStatus(),
        ],
      ),
    );
  }

  Widget _buildStatus() {
    final problem = _problem ?? widget.message;
    if (!widget.isLoading && problem == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(
        widget.isLoading ? 'Menghubungkan...' : problem!,
        textAlign: TextAlign.center,
        style: labelStyle.copyWith(
          color: widget.isLoading ? mutedTextColor : errorTextColor,
        ),
      ),
    );
  }
}
