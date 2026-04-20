import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/alert_history_item.dart';
import '../../models/journey.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  bool _loading = true;
  String? _error;
  int _segment = 0;

  List<AlertHistoryItem> _items = const [];
  List<Journey> _journeys = const [];

  final _dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final appState = context.read<AppState>();
      final values = await Future.wait([
        appState.api.fetchAlertHistory(),
        appState.api.fetchJourneyHistory(),
      ]);

      if (!mounted) return;
      setState(() {
        _items = values[0] as List<AlertHistoryItem>;
        _journeys = values[1] as List<Journey>;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _openMap(AlertHistoryItem item) async {
    final uri = Uri.parse(
      'https://www.openstreetmap.org/?mlat=${item.latitude}&mlon=${item.longitude}#map=18/${item.latitude}/${item.longitude}',
    );

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open map link')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(onPressed: _loadHistory, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : Column(
              children: [
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('SOS Alerts'),
                      selected: _segment == 0,
                      onSelected: (_) => setState(() => _segment = 0),
                    ),
                    ChoiceChip(
                      label: const Text('Journeys'),
                      selected: _segment == 1,
                      onSelected: (_) => setState(() => _segment = 1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _segment == 0
                      ? _buildAlertHistory()
                      : _buildJourneyHistory(),
                ),
              ],
            ),
    );
  }

  Widget _buildAlertHistory() {
    if (_items.isEmpty) {
      return const Center(child: Text('No SOS alerts in history yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.message,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text('Time: ${_dateFormat.format(item.createdAt.toLocal())}'),
                Text(
                  'Coordinates: ${item.latitude.toStringAsFixed(5)}, ${item.longitude.toStringAsFixed(5)}',
                ),
                Text('Recipients: ${item.recipientCount}'),
                Text(
                  'Status: ${item.status.toUpperCase()}',
                  style: TextStyle(
                    color: item.status == 'sent'
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _openMap(item),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Open Map'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildJourneyHistory() {
    if (_journeys.isEmpty) {
      return const Center(child: Text('No journeys in history yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _journeys.length,
      itemBuilder: (context, index) {
        final journey = _journeys[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Journey #${journey.id}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Started: ${_dateFormat.format(journey.startTime.toLocal())}',
                ),
                Text('Duration: ${journey.durationMinutes} minutes'),
                Text(
                  'Start: ${journey.startLat.toStringAsFixed(5)}, ${journey.startLng.toStringAsFixed(5)}',
                ),
                Text(
                  'Destination: ${journey.destinationLat.toStringAsFixed(5)}, ${journey.destinationLng.toStringAsFixed(5)}',
                ),
                Text(
                  'Status: ${journey.status.toUpperCase()}',
                  style: TextStyle(
                    color: journey.status == 'completed'
                        ? Colors.green.shade700
                        : journey.status == 'sos_triggered'
                        ? Colors.red.shade700
                        : Colors.orange.shade700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
