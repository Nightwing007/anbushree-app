import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class VolumeSosService {
  static const EventChannel _eventChannel = EventChannel(
    'anbushree/volume_sos',
  );

  StreamSubscription<dynamic>? _subscription;

  void startListening(VoidCallback onTriggered) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }

    _subscription?.cancel();
    _subscription = _eventChannel.receiveBroadcastStream().listen((event) {
      if (event == 'triggered') {
        onTriggered();
      }
    });
  }

  Future<void> stopListening() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
