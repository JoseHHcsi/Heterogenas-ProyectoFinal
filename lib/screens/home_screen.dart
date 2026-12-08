import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/trivia_repository.dart';
import '../platform/platform_features.dart';
import 'import_pack_screen.dart';
import 'lobby_screen.dart';

/// Pantalla 2: unirse a una sala con código o crear una como anfitrión.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repo});

  final TriviaRepository repo;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _code = TextEditingController();
  final _nickname = TextEditingController();
  late Future<List<QuestionPack>> _packs = widget.repo.fetchPacks();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Web: un enlace compartido como https://.../?code=ABCDE rellena el código.
    if (PlatformFeatures.isWeb) {
      _code.text = Uri.base.queryParameters['code'] ?? '';
    }
  }

  Future<void> _run(Future<Room> Function() action, {required bool isHost}) async {
    setState(() => _busy = true);
    try {
      final room = await action();
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LobbyScreen(repo: widget.repo, room: room, isHost: isHost),
      ));
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trivia Party'),
        actions: [
          if (PlatformFeatures.canImportPacksFromFile)
            IconButton(
              tooltip: 'Importar preguntas desde CSV',
              icon: const Icon(Icons.upload_file),
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => ImportPackScreen(repo: widget.repo)),
                );
                if (created == true) setState(() => _packs = widget.repo.fetchPacks());
              },
            ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Unirse a una partida', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Código de sala', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nickname,
                decoration: const InputDecoration(labelText: 'Tu apodo', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.login),
                label: const Text('Unirme'),
                onPressed: _busy
                    ? null
                    : () => _run(
                          () => widget.repo.joinRoom(_code.text, _nickname.text.trim().isEmpty ? 'Jugador' : _nickname.text.trim()),
                          isHost: false,
                        ),
              ),
              const SizedBox(height: 40),
              Text('Ser anfitrión', style: theme.textTheme.titleLarge),
              Text(
                'Elige un pack y proyecta la partida en la pantalla grande.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<QuestionPack>>(
                future: _packs,
                builder: (context, snap) {
                  if (snap.hasError) return Text('Error: ${snap.error}');
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  return Column(
                    children: [
                      for (final pack in snap.data!)
                        Card(
                          child: ListTile(
                            leading: Icon(pack.isPublic ? Icons.public : Icons.folder),
                            title: Text(pack.title),
                            trailing: const Icon(Icons.play_arrow),
                            onTap: _busy ? null : () => _run(() => widget.repo.createRoom(pack.id), isHost: true),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
