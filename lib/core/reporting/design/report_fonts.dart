import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

/// Loads embedded Unicode TTF fonts (FreeSans Regular & Bold supporting
/// ₹, €, $, £, ¥, Malayalam, Latin Extended) and the official transparent logo.
class ReportAssetsBundle {
  const ReportAssetsBundle({
    required this.regularFont,
    required this.boldFont,
    this.logoBytes,
  });

  final pw.Font regularFont;
  final pw.Font boldFont;
  final Uint8List? logoBytes;

  static ReportAssetsBundle? _cached;

  /// Runtime loader using Flutter `rootBundle` with in-memory cache.
  static Future<ReportAssetsBundle> load() async {
    if (_cached != null) return _cached!;
    final regData = await rootBundle.load('assets/fonts/FreeSans.ttf');
    final boldData = await rootBundle.load('assets/fonts/FreeSansBold.ttf');
    Uint8List? logo;
    try {
      final logoData = await rootBundle.load(
        'assets/branding/smart_money_logo.png',
      );
      logo = logoData.buffer.asUint8List();
    } catch (_) {
      logo = null;
    }
    _cached = ReportAssetsBundle(
      regularFont: pw.Font.ttf(regData),
      boldFont: pw.Font.ttf(boldData),
      logoBytes: logo,
    );
    return _cached!;
  }

  /// Headless Dart/test loader reading bundled assets directly from disk.
  static Future<ReportAssetsBundle> loadFromDisk({
    String regularPath = 'assets/fonts/FreeSans.ttf',
    String boldPath = 'assets/fonts/FreeSansBold.ttf',
    String logoPath = 'assets/branding/smart_money_logo.png',
  }) async {
    final regBytes = await File(regularPath).readAsBytes();
    final boldBytes = await File(boldPath).readAsBytes();
    Uint8List? logo;
    final logoFile = File(logoPath);
    if (logoFile.existsSync()) {
      logo = await logoFile.readAsBytes();
    }
    return ReportAssetsBundle(
      regularFont: pw.Font.ttf(ByteData.sublistView(regBytes)),
      boldFont: pw.Font.ttf(ByteData.sublistView(boldBytes)),
      logoBytes: logo,
    );
  }
}
