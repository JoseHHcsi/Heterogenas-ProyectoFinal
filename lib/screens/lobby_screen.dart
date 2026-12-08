import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/trivia_repository.dart';
import '../platform/platform_features.dart';
import 'game_screen.dart';

/// Pantalla 3: sala de espera. Los jugadores aparecen en vivo.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.repo, required this.room, required this.isHost});

  final TriviaRepository repo;
  final Room room;
  final bool isHost;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  StreamSubscription<Room>? _roomSub;

  @override
  void initState() {
    super.initState();
    _roomSub = widget.repo.watchRoom(widget.room.id).listen(_onRoom);
  }

  bool _started = false;
  bool _starting = false;

  void _onRoom(Room room) {
    if (room.status == RoomStatus.lobby || _started || !mounted) return;
    _started = true;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => GameScreen(repo: widget.repo, roomId: room.id, isHost: widget.isHost),
    ));
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      // No depende solo de Realtime: con la respuesta del servidor ya avanzamos.
      _onRoom(await widget.repo.advanceRoom(widget.room.id));
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  void dispose() {
    _roomSub?.cancel();
    super.dispose();
  }

  Future<void> _copyLink() async {
    final link = Uri.base.replace(queryParameters: {'code': widget.room.code}).toString();
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enlace copiado')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.isHost ? 'Tu sala' : 'Esperando al anfitrión')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text('Código de sala', style: theme.textTheme.titleMedium),
            SelectableText(
              widget.room.code,
              style: theme.textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 8,
                color: theme.colorScheme.primary,
              ),
            ),
            if (PlatformFeatures.canShareRoomLink)
              TextButton.icon(
                icon: const Icon(Icons.link),
                label: const Text('Copiar enlace de invitación'),
                onPressed: _copyLink,
              ),
            const SizedBox(height: 24),
            Expanded(
              child: StreamBuilder<List<Player>>(
                stream: widget.repo.watchPlayers(widget.room.id),
                builder: (context, snap) {
                  final players = snap.data ?? const <Player>[];
                  if (players.isEmpty) {
                    return const Center(child: Text('Todavía no hay jugadores…'));
                  }
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final p in players)
                        Chip(avatar: const Icon(Icons.person), label: Text(p.nickname)),
                    ],
                  );
                },
              ),
            ),
            if (widget.isHost)
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('Empezar partida'),
                onPressed: _starting ? null : _start,
              ),
          ],
        ),
      ),
    );
  }
}
