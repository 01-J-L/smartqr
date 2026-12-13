// Generates assets/icon/app_icon.png: a navy tile with a real, scannable
// SmartQR code. Replace the PNG with your own logo any time, then re-run:
//   dart run tool/generate_icon.dart && dart run flutter_launcher_icons
//
// The QR matrix comes from package:qr (the encoder qr_flutter also uses),
// applied straight onto the module grid so no painting API quirks can bite.
// Rounded corners are filled by hand with a distance test, since this
// version of package:image strokes rather than fills when radius is set.
// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';

const _size = 1024;
const _margin = 150;
const _radius = 140;
const _quiet = 90;

Future<void> main() async {
  // Pre-compute the QR grid so the panel and the modules share one pass.
  final qr = QrImage(QrCode.fromData(
    data: 'SmartQR',
    errorCorrectLevel: QrErrorCorrectLevel.H,
  ));
  final modules = qr.moduleCount;
  final panelSize = _size - _margin * 2 - _quiet * 2;
  final cell = panelSize / modules;
  final origin = _margin + _quiet;

  bool isModuleDark(int px, int py) {
    if (px < origin || py < origin) return false;
    final col = ((px - origin) / cell).floor();
    final row = ((py - origin) / cell).floor();
    if (col < 0 || row < 0 || col >= modules || row >= modules) return false;
    return qr.isDark(row, col);
  }

  final image = img.Image(width: _size, height: _size);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      final insidePanel = _insideRoundedRect(x, y);
      if (!insidePanel) {
        image.setPixelRgb(x, y, 0x0F, 0x1A, 0x44);
      } else if (isModuleDark(x, y)) {
        image.setPixelRgb(x, y, 0x0F, 0x1A, 0x44);
      } else {
        image.setPixelRgb(x, y, 0xFF, 0xFF, 0xFF);
      }
    }
  }

  final out = File('assets/icon/app_icon.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(img.encodePng(image));
  stdout.writeln('Wrote ${out.path} ($_size x $_size, $modules x $modules QR)');
}

/// True when (x, y) falls inside the white panel, corners rounded.
bool _insideRoundedRect(int x, int y) {
  if (x < _margin || y < _margin) return false;
  if (x >= _size - _margin || y >= _size - _margin) return false;

  final nearLeft = x < _margin + _radius;
  final nearRight = x >= _size - _margin - _radius;
  final nearTop = y < _margin + _radius;
  final nearBottom = y >= _size - _margin - _radius;
  if (!(nearLeft || nearRight) || !(nearTop || nearBottom)) return true;

  final cx = nearLeft ? _margin + _radius : _size - _margin - _radius - 1;
  final cy = nearTop ? _margin + _radius : _size - _margin - _radius - 1;
  final dx = (x - cx).toDouble();
  final dy = (y - cy).toDouble();
  return dx * dx + dy * dy <= _radius * _radius;
}
