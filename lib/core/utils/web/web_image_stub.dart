import 'dart:typed_data';

/// Phones use the native compressor; this is never called outside the browser.
Future<Uint8List?> resizeInBrowser(String url, {required int side, required int quality}) async => null;
