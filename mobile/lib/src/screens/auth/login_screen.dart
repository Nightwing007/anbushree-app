import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/api_service.dart';
import '../../state/app_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onOpenSignup});

  final VoidCallback onOpenSignup;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await context.read<AppState>().login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } on ApiException catch (error) {
      setState(() {
        _error = error.message;
      });
    } catch (_) {
      setState(() {
        _error = 'Unable to log in. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _openServerSettings() async {
    await showDialog<void>(
      context: context,
      builder: (context) => const _ServerSettingsDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.security,
                  color: Colors.white,
                  size: 34,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'AnbuShree',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Personal safety, journeys and SOS alerts.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 14),
              if (_error != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEEE6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFFB23A14)),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _login,
                  child: Text(_loading ? 'Logging in...' : 'Log In'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _loading ? null : _openServerSettings,
                  icon: const Icon(Icons.settings_ethernet),
                  label: const Text('Server Settings'),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'For same Wi-Fi, open Server Settings and enter http://<your-pc-ip>:8000',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('New user?'),
                  TextButton(
                    onPressed: _loading ? null : widget.onOpenSignup,
                    child: const Text('Create account'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServerSettingsDialog extends StatefulWidget {
  const _ServerSettingsDialog();

  @override
  State<_ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<_ServerSettingsDialog> {
  late final TextEditingController _controller;
  late final AppState _appState;
  late String _info;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _appState = context.read<AppState>();
    _controller = TextEditingController(
      text: _appState.backendSettings.currentUrl,
    );
    _info = 'Current backend: ${_appState.backendSettings.currentUrl}';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _resetToDefault() async {
    setState(() => _busy = true);
    await _appState.resetBackendUrl();
    if (!mounted) return;
    _controller.text = _appState.backendSettings.defaultUrl;
    setState(() {
      _info = 'Reset done. Using ${_appState.backendSettings.defaultUrl}';
      _busy = false;
    });
  }

  Future<void> _saveAndTest() async {
    setState(() => _busy = true);
    try {
      final success = await _appState.testBackendUrl(_controller.text);
      if (!mounted) return;
      if (!success) {
        setState(() {
          _info = 'Connection failed. Verify URL and backend status.';
          _busy = false;
        });
        return;
      }

      await _appState.saveBackendUrl(_controller.text);
      if (!mounted) return;
      setState(() {
        _info = 'Connected and saved: ${_appState.backendSettings.currentUrl}';
        _busy = false;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _info = error.message;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Server Settings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Backend URL',
              hintText: 'http://192.168.1.10:8000',
            ),
          ),
          const SizedBox(height: 12),
          Text(_info, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Text(
            'Default: ${_appState.backendSettings.defaultUrl}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : _resetToDefault,
          child: const Text('Reset Default'),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        ElevatedButton(
          onPressed: _busy ? null : _saveAndTest,
          child: const Text('Save and Test'),
        ),
      ],
    );
  }
}
