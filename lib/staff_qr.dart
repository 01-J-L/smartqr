import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'database.dart';
import 'qr_payload.dart';

/// Staff screen that displays the QR code students scan to join the queue.
///
/// The counter and offered service come from the account's admin-made
/// assignment, so staff cannot change them here — only the admin can.
class StaffQrScreen extends StatefulWidget {
  const StaffQrScreen({super.key});

  @override
  State<StaffQrScreen> createState() => _StaffQrScreenState();
}

class _StaffQrScreenState extends State<StaffQrScreen> {
  static const Color headerNavy = Color(0xFF0D1B48);
  static const Color primaryBlue = Color(0xFF1E88E5);
  static const Color pageBg = Color(0xFFF6F8FB);
  static const Color textGrey = Color(0xFF6B7280);
  static const Color qrInk = Color(0xFF0F1E5C);

  String _counter = kCounterList.first;
  String _service = kServiceList.first;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;

    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && args.isNotEmpty) {
      _counter = args;
    } else {
      _counter = Session.counter;
    }
    _service = Session.service;
  }

  String get _payload => encodeQueueQr(counter: _counter, service: _service);

  void _openQueueManagement() {
    Navigator.pushNamed(context, '/queue-management');
  }

  void _flash(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Renders the on-screen QR to a PNG and saves it to the device gallery so
  /// the staff member can print it or show it from the phone's photos.
  Future<void> _downloadQr() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final painter = QrPainter(
        data: _payload,
        version: QrVersions.auto,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: qrInk,
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: qrInk,
        ),
      );
      final image = await painter.toImage(720);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('QR image could not be rendered.');

      final safeName = _counter.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'smartqr_${safeName}_qr.png'));
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      try {
        await Gal.putImage(file.path, album: 'SmartQR');
        _flash('QR code saved to your photos (SmartQR album).');
      } catch (_) {
        // Gallery unavailable (e.g. desktop build): keep the file and tell
        // the staff member where it is.
        _flash('QR code saved to: ${file.path}');
      }
    } catch (e) {
      _flash('Could not download the QR code: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      body: Column(
        children: [
          // ─── TOP APP BAR ──────────────────────────────────────
          Container(
            color: headerNavy,
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    onPressed: () =>
                        Navigator.canPop(context) ? Navigator.pop(context) : null,
                  ),
                  const Expanded(
                    child: Center(
                      child: Text(
                        'STUDENT QUEUE QR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'COUNTER',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: Color(0xFF1E2B58),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _ReadOnlyField(text: _counter, icon: Icons.storefront_outlined),
                  const SizedBox(height: 16),

                  const Text(
                    'SERVICE OFFERED',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: Color(0xFF1E2B58),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _ReadOnlyField(text: _service, icon: Icons.miscellaneous_services_outlined),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          size: 14, color: textGrey),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Counter and service are assigned by the admin.',
                          style: TextStyle(fontSize: 11.5, color: textGrey),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ─── QR CARD ───────────────────────────────────
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'SCAN TO JOIN QUEUE',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: headerNavy,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFFE5E7EB),
                              width: 1.2,
                            ),
                          ),
                          child: QrImageView(
                            data: _payload,
                            version: QrVersions.auto,
                            size: 220,
                            backgroundColor: Colors.white,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: qrInk,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: qrInk,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '$_service • $_counter',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Students scan this code with their phone\nthen submit the request form.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _downloadQr,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryBlue,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_rounded,
                              color: Colors.white, size: 20),
                      label: const Text(
                        'DOWNLOAD QR CODE',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _openQueueManagement,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFC7D0E0), width: 1.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.format_list_bulleted_rounded,
                          color: headerNavy, size: 20),
                      label: const Text(
                        'OPEN QUEUE MANAGEMENT',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: headerNavy,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Non-editable stand-in for the old dropdowns: staff may view their
/// assignment but only the admin can change it.
class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.text, required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF1F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFDDE2E8), width: 1.2),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF6B7280)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          const Icon(Icons.lock_outline_rounded,
              size: 16, color: Color(0xFF94A3B8)),
        ],
      ),
    );
  }
}
