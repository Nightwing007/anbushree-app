import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../models/journey.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  StreamSubscription<Position>? _positionSubscription;
  Timer? _timer;

  LatLng? _currentPoint;
  LatLng? _startPoint;
  LatLng? _destinationPoint;
  Journey? _activeJourney;

  bool _selectingStart = true;
  bool _busy = false;
  bool _safetyDialogVisible = false;

  int _presetMinutes = 15;
  final TextEditingController _customMinutesController =
      TextEditingController();

  String? _status;

  @override
  void initState() {
    super.initState();
    _initializeLocationAndJourney();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _timer?.cancel();
    _customMinutesController.dispose();
    super.dispose();
  }

  Future<void> _initializeLocationAndJourney() async {
    final appState = context.read<AppState>();
    final locationReady = await appState.ensureLocationReady();

    if (!locationReady) {
      setState(() {
        _status =
            'Location permission and services are required for journey tracking and SOS.';
      });
    }

    final position = await appState.getCurrentOrLastKnownPosition();
    if (position != null) {
      appState.setLatestPosition(position);
      final point = LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() {
        _currentPoint = point;
        _startPoint ??= point;
      });
    }

    _positionSubscription = appState.watchPosition().listen((position) {
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      appState.setLatestPosition(position);
      setState(() {
        _currentPoint = point;
        _startPoint ??= point;
      });
    });

    await _loadActiveJourney();
  }

  Future<void> _loadActiveJourney() async {
    try {
      final journey = await context.read<AppState>().api.fetchActiveJourney();
      if (!mounted) return;
      setState(() {
        _activeJourney = journey;
      });
      _startTicker();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.message;
      });
    }
  }

  void _startTicker() {
    _timer?.cancel();
    if (_activeJourney == null) {
      return;
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || _activeJourney == null) {
        return;
      }

      final remaining = _remainingDuration;
      if (remaining <= Duration.zero && !_safetyDialogVisible) {
        await _showSafetyDialog();
      }

      if (mounted) {
        setState(() {});
      }
    });
  }

  Duration get _remainingDuration {
    if (_activeJourney == null) {
      return Duration.zero;
    }

    final now = DateTime.now().toUtc();
    final expectedEnd = _activeJourney!.expectedEndTime.toUtc();
    final difference = expectedEnd.difference(now);
    return difference.isNegative ? Duration.zero : difference;
  }

  int _durationMinutes() {
    final custom = int.tryParse(_customMinutesController.text.trim());
    if (custom != null && custom > 0) {
      return custom;
    }
    return _presetMinutes;
  }

  bool _isValidPoint(LatLng point) {
    return point.latitude.isFinite && point.longitude.isFinite;
  }

  Future<void> _startJourney() async {
    final start = _startPoint;
    final destination = _destinationPoint;
    final minutes = _durationMinutes();

    if (start == null || destination == null) {
      setState(() {
        _status = 'Select start and destination points on the map first.';
      });
      return;
    }

    if (!_isValidPoint(start) || !_isValidPoint(destination)) {
      setState(() {
        _status = 'Invalid map coordinates selected.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _status = null;
    });

    try {
      final journey = await context.read<AppState>().api.startJourney(
        startLat: start.latitude,
        startLng: start.longitude,
        destinationLat: destination.latitude,
        destinationLng: destination.longitude,
        durationMinutes: minutes,
      );

      if (!mounted) return;
      setState(() {
        _activeJourney = journey;
      });
      _startTicker();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _extendJourney(int minutes) async {
    if (_activeJourney == null) return;

    try {
      final journey = await context.read<AppState>().api.extendJourney(minutes);
      if (!mounted) return;
      setState(() {
        _activeJourney = journey;
        _status = 'Journey extended by $minutes minutes.';
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.message;
      });
    }
  }

  Future<void> _endJourney({String? message}) async {
    if (_activeJourney == null) return;

    try {
      await context.read<AppState>().api.endJourney();
      if (!mounted) return;
      setState(() {
        _activeJourney = null;
        _status = message ?? 'Journey completed safely.';
      });
      _timer?.cancel();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.message;
      });
    }
  }

  Future<void> _unsafeSafetyResponse() async {
    final current = _currentPoint;
    try {
      await context.read<AppState>().api.safetyCheckJourney(
        isSafe: false,
        message: 'Unsafe response from journey safety check',
        latitude: current?.latitude,
        longitude: current?.longitude,
      );
      if (!mounted) return;
      setState(() {
        _activeJourney = null;
        _status = 'Unsafe response recorded and SOS dispatched.';
      });
      _timer?.cancel();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = error.message;
      });
    }
  }

  Future<void> _showSafetyDialog() async {
    if (_safetyDialogVisible || !mounted) {
      return;
    }

    _safetyDialogVisible = true;
    final isSafe = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Are you safe?'),
          content: const Text(
            'Your journey timer has expired. Confirm if you are safe or trigger SOS.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('I am unsafe'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('I am safe'),
            ),
          ],
        );
      },
    );

    if (!mounted) {
      _safetyDialogVisible = false;
      return;
    }

    if (isSafe == true) {
      await _endJourney(message: 'Safety check confirmed. Journey completed.');
    } else if (isSafe == false) {
      await _unsafeSafetyResponse();
    }

    _safetyDialogVisible = false;
  }

  Future<void> _sendManualSos() async {
    try {
      await context.read<AppState>().sendSosFromCurrentLocation(
        message: 'Manual SOS from home screen',
        source: 'manual',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('SOS alert sent successfully')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  void _onMapTap(LatLng point) {
    if (!_isValidPoint(point)) {
      return;
    }

    setState(() {
      if (_selectingStart) {
        _startPoint = point;
      } else {
        _destinationPoint = point;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remainingDuration;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            onPressed: _loadActiveJourney,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (_status != null)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2E6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_status!),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live Location and Map',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Select Start'),
                        selected: _selectingStart,
                        onSelected: (_) =>
                            setState(() => _selectingStart = true),
                      ),
                      ChoiceChip(
                        label: const Text('Select Destination'),
                        selected: !_selectingStart,
                        onSelected: (_) =>
                            setState(() => _selectingStart = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 260,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: kIsWeb
                          ? Container(
                              color: const Color(0xFFFFF5EB),
                              alignment: Alignment.center,
                              child: const Text(
                                'Map preview is disabled on web in this build.',
                              ),
                            )
                          : FlutterMap(
                              options: MapOptions(
                                initialCenter:
                                    _currentPoint ??
                                    const LatLng(20.5937, 78.9629),
                                initialZoom: 13,
                                onTap: (_, point) => _onMapTap(point),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName:
                                      'com.nightwing.anbushree',
                                ),
                                MarkerLayer(
                                  markers: [
                                    if (_currentPoint != null)
                                      Marker(
                                        point: _currentPoint!,
                                        width: 44,
                                        height: 44,
                                        child: const Icon(
                                          Icons.my_location,
                                          color: Colors.blue,
                                          size: 30,
                                        ),
                                      ),
                                    if (_startPoint != null)
                                      Marker(
                                        point: _startPoint!,
                                        width: 44,
                                        height: 44,
                                        child: const Icon(
                                          Icons.trip_origin,
                                          color: Color(0xFFF57C00),
                                          size: 30,
                                        ),
                                      ),
                                    if (_destinationPoint != null)
                                      Marker(
                                        point: _destinationPoint!,
                                        width: 44,
                                        height: 44,
                                        child: const Icon(
                                          Icons.location_on,
                                          color: Colors.redAccent,
                                          size: 30,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Start: ${_startPoint == null ? 'not selected' : '${_startPoint!.latitude.toStringAsFixed(5)}, ${_startPoint!.longitude.toStringAsFixed(5)}'}',
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Destination: ${_destinationPoint == null ? 'not selected' : '${_destinationPoint!.latitude.toStringAsFixed(5)}, ${_destinationPoint!.longitude.toStringAsFixed(5)}'}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _activeJourney == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Start Safe Journey',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final value in const [15, 30, 60])
                              ChoiceChip(
                                label: Text('$value min'),
                                selected: _presetMinutes == value,
                                onSelected: (_) {
                                  setState(() {
                                    _presetMinutes = value;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _customMinutesController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Custom duration (minutes)',
                            prefixIcon: Icon(Icons.timer_outlined),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _busy ? null : _startJourney,
                            icon: const Icon(Icons.play_arrow),
                            label: Text(
                              _busy ? 'Starting...' : 'Start Journey',
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Active Journey',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Remaining time'),
                              Text(
                                _formatDuration(remaining),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () => _extendJourney(5),
                              child: const Text('+5 min'),
                            ),
                            OutlinedButton(
                              onPressed: () => _extendJourney(10),
                              child: const Text('+10 min'),
                            ),
                            OutlinedButton(
                              onPressed: () => _extendJourney(15),
                              child: const Text('+15 min'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => _endJourney(),
                            child: const Text('Mark Safe and End Journey'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _unsafeSafetyResponse,
                            child: const Text('I Feel Unsafe (Trigger SOS)'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Emergency SOS',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Use this button for immediate alerts. Android volume-button long press also triggers SOS.',
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _sendManualSos,
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: const Text('Send SOS Now'),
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

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
