import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/trivia_repository.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(url: SupabaseConfig.url, publishableKey: SupabaseConfig.publishableKey);
  }
  runApp(const TriviaPartyApp());
}

class TriviaPartyApp extends StatelessWidget {
  const TriviaPartyApp({super.key});

  static const seed = Color(0xFF6C3CE1);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trivia Party',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark, useMaterial3: true),
      home: SupabaseConfig.isConfigured ? const AuthGate() : const _MissingConfig(),
    );
  }
}

/// Muestra login o inicio según la sesión de Supabase (compartida por cuenta
/// entre Android, Windows y Web).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      builder: (context, _) {
        if (client.auth.currentSession == null) return const LoginScreen();
        return HomeScreen(repo: TriviaRepository(client));
      },
    );
  }
}

class _MissingConfig extends StatelessWidget {
  const _MissingConfig();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Falta configurar Supabase.\n\n'
            'Compila con --dart-define=SUPABASE_URL=... '
            'y --dart-define=SUPABASE_PUBLISHABLE_KEY=...',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
