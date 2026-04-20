import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import '../services/volume_sos_service.dart';
import '../state/app_state.dart';
import 'tabs/contacts_tab.dart';
import 'tabs/history_tab.dart';
import 'tabs/home_tab.dart';
import 'tabs/profile_tab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final VolumeSosService _volumeSosService = VolumeSosService();
  int _index = 0;
  DateTime? _lastVolumeSosAt;

  @override
  void initState() {
    super.initState();
    _volumeSosService.startListening(_onVolumeSosTriggered);
  }

  @override
  void dispose() {
    _volumeSosService.stopListening();
    super.dispose();
  }

  Future<void> _onVolumeSosTriggered() async {
    final now = DateTime.now();
    if (_lastVolumeSosAt != null &&
        now.difference(_lastVolumeSosAt!) < const Duration(seconds: 8)) {
      return;
    }
    _lastVolumeSosAt = now;

    try {
      await context.read<AppState>().sendSosFromCurrentLocation(
        message: 'Emergency SOS triggered from volume button',
        source: 'native_volume',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('SOS alert sent from volume trigger')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to send SOS from volume trigger')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = <Widget>[HomeTab(), ContactsTab(), HistoryTab(), ProfileTab()];

    return Scaffold(
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.people_alt_outlined),
            label: 'Contacts',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
