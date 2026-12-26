import 'dart:io';

/// Tailscale memakai alamat 100.64.0.0 sampai 100.127.255.255.
bool isTailscaleAddress(String address) {
  final parts = address.split('.').map(int.parse).toList();
  return parts[0] == 100 && parts[1] >= 64 && parts[1] <= 127;
}

/// Alamat yang dibagikan ke teman lewat kode room.
///
/// Tailscale didahulukan karena bisa dipakai dari lokasi berbeda. Tanpa
/// Tailscale, alamat WiFi yang dipakai. Null berarti tidak ada jaringan.
Future<String?> findHostAddress() async {
  final networks = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  );
  String? wifi;
  for (final network in networks) {
    // Sebagian operator seluler memakai rentang alamat yang sama.
    final isCellular = RegExp(
      '^(rmnet|ccmni|pdp|seth)',
    ).hasMatch(network.name);
    if (isCellular) continue;
    for (final item in network.addresses) {
      if (isTailscaleAddress(item.address)) return item.address;
      if (RegExp('^(wlan|swlan|ap|eth)').hasMatch(network.name)) {
        wifi ??= item.address;
      }
    }
  }
  return wifi;
}
