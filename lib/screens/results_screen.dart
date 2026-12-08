import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/trivia_repository.dart';

/// Pantalla 5: podio y ranking final.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.repo, required this.roomId});

  final TriviaRepository repo;
  final String roomId;

  static const _medals = ['🥇', '🥈', '🥉'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Resultados')),
      body: StreamBuilder<List<Player>>(
        stream: repo.watchPlayers(roomId),
        builder: (context, snap) {
          final players = snap.data;
          if (players == null) return const Center(child: CircularProgressIndicator());
          if (players.isEmpty) return const Center(child: Text('Nadie jugó esta vez.'));
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text('¡Ganó ${players.first.nickname}!',
                      textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 24),
                  for (var i = 0; i < players.length; i++)
                    Card(
                      child: ListTile(
                        leading: Text(i < 3 ? _medals[i] : '${i + 1}', style: const TextStyle(fontSize: 28)),
                        title: Text(players[i].nickname),
                        trailing: Text('${players[i].score} pts', style: theme.textTheme.titleMedium),
                        selected: players[i].userId == repo.userId,
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Volver al inicio'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
