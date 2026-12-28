import 'package:flutter/widgets.dart';

import '../components/home_form.dart';
import '../components/sheet_page.dart';

/// Layar pertama: membuat room atau bergabung dengan kode.
class HomeScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return SheetPage(
      pictureMiddle: 0.4,
      child: HomeForm(
        isLoading: isLoading,
        message: message,
        onCreate: onCreate,
        onJoin: onJoin,
      ),
    );
  }
}
