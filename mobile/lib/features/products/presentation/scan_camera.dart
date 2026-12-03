import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The camera preview of the scanner. Widget tests replace it, since the
/// real one needs the platform camera.
abstract class ScanCamera {
  const ScanCamera();

  Widget build({
    required ValueChanged<String> onCode,
    required ValueNotifier<bool> torch,
    required ValueNotifier<bool> paused,
    required WidgetBuilder denied,
  });
}

final scanCameraProvider = Provider<ScanCamera>((ref) {
  return const MobileScanCamera();
});

/// Whether the camera rationale was already accepted on this phone.
class CameraRationale {
  CameraRationale({Future<SharedPreferences> Function()? preferences})
    : _preferences = preferences ?? SharedPreferences.getInstance;

  static const key = 'ng.camera.rationale_seen';

  final Future<SharedPreferences> Function() _preferences;

  Future<bool> seen() async => (await _preferences()).getBool(key) ?? false;

  Future<void> accept() async => (await _preferences()).setBool(key, true);
}

final cameraRationaleProvider = Provider<CameraRationale>((ref) {
  return CameraRationale();
});

/// Retail barcodes only (EAN-8, EAN-13, UPC-A, UPC-E).
class MobileScanCamera extends ScanCamera {
  const MobileScanCamera();

  @override
  Widget build({
    required ValueChanged<String> onCode,
    required ValueNotifier<bool> torch,
    required ValueNotifier<bool> paused,
    required WidgetBuilder denied,
  }) {
    return _MobileScanView(
      onCode: onCode,
      torch: torch,
      paused: paused,
      denied: denied,
    );
  }
}

class _MobileScanView extends StatefulWidget {
  const _MobileScanView({
    required this.onCode,
    required this.torch,
    required this.paused,
    required this.denied,
  });

  final ValueChanged<String> onCode;
  final ValueNotifier<bool> torch;
  final ValueNotifier<bool> paused;
  final WidgetBuilder denied;

  @override
  State<_MobileScanView> createState() => _MobileScanViewState();
}

class _MobileScanViewState extends State<_MobileScanView>
    with WidgetsBindingObserver {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const <BarcodeFormat>[
      BarcodeFormat.ean8,
      BarcodeFormat.ean13,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.torch.addListener(_syncTorch);
    widget.paused.addListener(_syncPaused);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.torch.removeListener(_syncTorch);
    widget.paused.removeListener(_syncPaused);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_controller.value.isInitialized) {
      return;
    }
    if (state == AppLifecycleState.resumed && !widget.paused.value) {
      unawaited(_controller.start());
    } else if (state == AppLifecycleState.inactive) {
      unawaited(_controller.stop());
    }
  }

  void _syncTorch() {
    final on = _controller.value.torchState == TorchState.on;
    if (on != widget.torch.value) {
      unawaited(_controller.toggleTorch());
    }
  }

  void _syncPaused() {
    unawaited(widget.paused.value ? _controller.stop() : _controller.start());
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: _controller,
      onDetect: (BarcodeCapture capture) {
        for (final barcode in capture.barcodes) {
          final value = barcode.rawValue;
          if (value != null) {
            widget.onCode(value);
            return;
          }
        }
      },
      errorBuilder: (BuildContext context, MobileScannerException error) {
        return widget.denied(context);
      },
    );
  }
}
