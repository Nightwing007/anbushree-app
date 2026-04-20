import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'src/screens/auth/login_screen.dart';
import 'src/screens/auth/signup_screen.dart';
import 'src/screens/home_shell.dart';
import 'src/state/app_state.dart';
import 'src/theme/app_theme.dart';

void main() {
  runApp(const AnbuShreeApp());
}

class AnbuShreeApp extends StatelessWidget {
  const AnbuShreeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..initialize(),
      child: MaterialApp(
        title: 'AnbuShree',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const RootGate(),
      ),
    );
  }
}

class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    if (appState.isInitializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (appState.isAuthenticated) {
      return const HomeShell();
    }

    return const AuthFlow();
  }
}

class AuthFlow extends StatefulWidget {
  const AuthFlow({super.key});

  @override
  State<AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<AuthFlow> {
  bool _showSignup = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: _showSignup
          ? SignupScreen(
              key: const ValueKey('signup'),
              onOpenLogin: () => setState(() => _showSignup = false),
            )
          : LoginScreen(
              key: const ValueKey('login'),
              onOpenSignup: () => setState(() => _showSignup = true),
            ),
    );
  }
}
