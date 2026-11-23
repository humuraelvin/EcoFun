import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Browser version of the photo compressor: draws the picked photo (a blob: URL) on a canvas,
/// scaled so its longest side is at most [side], and re-encodes it as JPEG.
/// The browser applies the photo's rotation, and HEIC photos from iPhones arrive as JPEG.
Future<Uint8List?> resizeInBrowser(String url, {required int side, required int quality}) async {
  final img = web.HTMLImageElement()..src = url;
  await img.decode().toDart;
  final w = img.naturalWidth, h = img.naturalHeight;
  if (w == 0 || h == 0) return null;
  final scale = math.min(1.0, side / math.max(w, h));
  final cw = math.max(1, (w * scale).round()), ch = math.max(1, (h * scale).round());
  final canvas = web.HTMLCanvasElement()
    ..width = cw
    ..height = ch;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  ctx.drawImage(img, 0, 0, cw, ch);
  final done = Completer<web.Blob?>();
  canvas.toBlob(((web.Blob? b) => done.complete(b)).toJS, 'image/jpeg', (quality / 100).toJS);
  final blob = await done.future;
  if (blob == null) return null;
  final buffer = await blob.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}
