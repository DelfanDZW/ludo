/// Kode room adalah alamat HP host yang disingkat menjadi 7 huruf.
library;

/// Huruf I, L, O, dan U tidak dipakai supaya kode tidak mudah salah baca.
const String _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// Mengubah alamat seperti 100.101.102.103 menjadi kode seperti 'CHJ-PCSS'.
String encodeRoomCode(String address) {
  final parts = address.split('.').map(int.parse).toList();
  if (parts.length != 4 || parts.any((part) => part < 0 || part > 255)) {
    throw FormatException('Alamat tidak sah', address);
  }
  var value = 0;
  for (final part in parts) {
    value = value * 256 + part;
  }
  value = value * 8 + value % 7;
  var code = '';
  for (var i = 0; i < 7; i++) {
    code = _alphabet[value % 32] + code;
    value = value ~/ 32;
  }
  return '${code.substring(0, 3)}-${code.substring(3)}';
}

/// Mengubah kode room menjadi alamat, atau null kalau kodenya salah ketik.
String? decodeRoomCode(String code) {
  final clean = code
      .toUpperCase()
      .replaceAll(RegExp('[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');
  if (clean.length != 7) return null;
  var value = 0;
  for (var i = 0; i < clean.length; i++) {
    final digit = _alphabet.indexOf(clean[i]);
    if (digit < 0) return null;
    value = value * 32 + digit;
  }
  final address = value ~/ 8;
  if (value % 8 != address % 7) return null;
  return [
    address ~/ 16777216,
    address ~/ 65536 % 256,
    address ~/ 256 % 256,
    address % 256,
  ].join('.');
}
