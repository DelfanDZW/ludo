import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'net/host_address.dart';
import 'net/room_client.dart';
import 'net/room_code.dart';
import 'net/room_host.dart';
import 'ui/screens/game_screen.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/lobby_screen.dart';
import 'ui/ludo_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const LudoApp());
}

/// Memakai [WidgetsApp], bukan Material, karena semua tombol dan panelnya
/// dibuat sendiri di `ui/ludo_theme.dart`.
class LudoApp extends StatelessWidget {
  const LudoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Ludo',
      color: backgroundColor,
      debugShowCheckedModeBanner: false,
      home: const LudoRoot(),
      pageRouteBuilder:
          <T>(RouteSettings settings, WidgetBuilder builder) {
            return PageRouteBuilder<T>(
              settings: settings,
              pageBuilder: (context, animation, secondaryAnimation) {
                return builder(context);
              },
            );
          },
    );
  }
}

/// Mengatur perpindahan dari layar awal, ke lobi, lalu ke permainan.
class LudoRoot extends StatefulWidget {
  const LudoRoot({super.key});

  @override
  State<LudoRoot> createState() => _LudoRootState();
}

class _LudoRootState extends State<LudoRoot> {
  /// Hanya terisi di HP host.
  RoomHost? _host;

  /// Null kalau bukan host, atau host-nya sedang tanpa jaringan.
  String? _address;

  RoomClient? _client;
  bool _isLoading = false;
  String? _message;

  /// Diganti setiap kembali ke lobi, supaya permainan berikutnya memakai layar
  /// baru. Ini penting kalau aplikasinya sedang di latar belakang saat itu.
  Key _gameKey = UniqueKey();

  @override
  void dispose() {
    _closeRoom();
    super.dispose();
  }

  Future<void> _create(String name) async {
    setState(() {
      _isLoading = true;
      _message = null;
    });
    final host = RoomHost();
    try {
      // Tanpa jaringan pun room tetap dibuat, supaya bisa melawan NPC.
      final address = await findHostAddress();
      await host.start();
      final client = await RoomClient.connect(
        address: '127.0.0.1',
        name: name,
        hostKey: host.hostKey,
      );
      _host = host;
      _address = address;
      _enter(client);
    } on RoomException catch (error) {
      await host.close();
      _showError(error.message);
    } on Exception {
      await host.close();
      _showError('Room gagal dibuat. Tutup aplikasinya, lalu coba lagi.');
    }
  }

  Future<void> _join(String name, String code) async {
    final address = decodeRoomCode(code);
    if (address == null) {
      _showError('Kode room-nya salah. Cek lagi huruf dan angkanya.');
      return;
    }
    setState(() {
      _isLoading = true;
      _message = null;
    });
    try {
      _enter(await RoomClient.connect(address: address, name: name));
    } on RoomException catch (error) {
      _showError(error.message);
    }
  }

  void _enter(RoomClient client) {
    if (!mounted) {
      unawaited(client.close());
      return;
    }
    client.addListener(_onRoomChanged);
    setState(() {
      _client = client;
      _isLoading = false;
    });
  }

  void _onRoomChanged() {
    if (!mounted) return;
    if (_client?.isClosed ?? false) {
      _exit(message: 'Sambungan ke host putus.');
    } else {
      setState(() {
        if (_client?.game == null) _gameKey = UniqueKey();
      });
    }
  }

  void _exit({String? message}) {
    _closeRoom();
    setState(() => _message = message);
  }

  /// Kalau HP ini host, room-nya ikut tertutup untuk semua pemain.
  void _closeRoom() {
    final client = _client;
    final host = _host;
    _client = null;
    _host = null;
    _address = null;
    if (client != null) {
      client.removeListener(_onRoomChanged);
      unawaited(client.close());
    }
    if (host != null) unawaited(host.close());
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Tombol kembali Android dimatikan selama berada di dalam room.
    return PopScope(
      canPop: _client == null,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: const Color(0x00000000),
        ),
        child: ColoredBox(
          color: backgroundColor,
          child: Padding(
            padding: MediaQuery.viewInsetsOf(context),
            child: _buildScreen(),
          ),
        ),
      ),
    );
  }

  Widget _buildScreen() {
    final client = _client;
    final address = _address;
    if (client == null) {
      return HomeScreen(
        isLoading: _isLoading,
        message: _message,
        onCreate: _create,
        onJoin: _join,
      );
    }
    if (client.game == null) {
      return LobbyScreen(
        client: client,
        roomCode: address == null ? null : encodeRoomCode(address),
        onExit: _exit,
      );
    }
    return GameScreen(key: _gameKey, client: client, onExit: _exit);
  }
}
