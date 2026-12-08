import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/trivia_repository.dart';
import '../platform/platform_features.dart';
import 'results_screen.dart';

const _optionColors = [Color(0xFFE53950), Color(0xFF1E88E5), Color(0xFFFDB813), Color(0xFF2E9E5B)];
const _optionIcons = [Icons.change_history, Icons.diamond_outlined, Icons.circle_outlined, Icons.square_outlined];

/// Pantalla 4: la partida. El anfitrión ve la pregunta en grande y avanza;
/// los jugadores responden desde su dispositivo.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.repo, required this.roomId, required this.isHost});

  final TriviaRepository repo;
  final String roomId;
  final bool isHost;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  StreamSubscription<Room>? _roomSub;
  Timer? _ticker;
  Room? _room;
  LiveQuestion? _question;
  int? _myChoice;
  int? _myPoints;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _roomSub = widget.repo.watchRoom(widget.roomId).listen(_onRoom);
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _onRoom(Room room) async {
    if (room.status == RoomStatus.finished) {
      if (!mounted || _finished) return;
      _finished = true;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ResultsScreen(repo: widget.repo, roomId: widget.roomId),
      ));
      return;
    }
    final positionChanged = room.currentPosition != _room?.currentPosition;
    final statusChanged = room.status != _room?.status;
    _room = room;
    if (!positionChanged && !statusChanged) return;
    final question = await widget.repo.currentQuestion(widget.roomId);
    if (!mounted) return;
    setState(() {
      if (positionChanged) {
        _myChoice = null;
        _myPoints = null;
      }
      _question = question;
    });
    if (room.status == RoomStatus.reveal && _myChoice != null) {
      await PlatformFeatures.answerFeedback(correct: _myChoice == question?.correctIndex);
    }
  }

  @override
  void dispose() {
    _roomSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  bool _advancing = false;

  Future<void> _advance() async {
    setState(() => _advancing = true);
    try {
      await _onRoom(await widget.repo.advanceRoom(widget.roomId));
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _advancing = false);
    }
  }

  int get _secondsLeft {
    final q = _question;
    if (q == null) return 0;
    final elapsed = DateTime.now().toUtc().difference(q.startedAt.toUtc()).inMilliseconds / 1000;
    return (q.timeLimitSeconds - elapsed).ceil().clamp(0, q.timeLimitSeconds);
  }

  Future<void> _answer(int index) async {
    if (_myChoice != null || _secondsLeft == 0) return;
    await PlatformFeatures.tapFeedback();
    setState(() => _myChoice = index);
    try {
      final points = await widget.repo.submitAnswer(widget.roomId, index);
      if (mounted) setState(() => _myPoints = points);
    } on PostgrestException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _question;
    final theme = Theme.of(context);
    final revealing = _room?.status == RoomStatus.reveal;
    return Scaffold(
      appBar: AppBar(
        title: Text(q == null ? 'Cargando…' : 'Pregunta ${q.position} de ${q.total}'),
        actions: [
          if (q != null && !revealing)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: Text('$_secondsLeft s', style: theme.textTheme.titleLarge)),
            ),
        ],
      ),
      body: q == null
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!revealing)
                    LinearProgressIndicator(value: _secondsLeft / q.timeLimitSeconds),
                  const SizedBox(height: 24),
                  Text(
                    q.prompt,
                    textAlign: TextAlign.center,
                    style: widget.isHost ? theme.textTheme.displaySmall : theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  Expanded(child: _optionsGrid(q, revealing)),
                  const SizedBox(height: 12),
                  _footer(theme, revealing, q),
                ],
              ),
            ),
    );
  }

  Widget _optionsGrid(LiveQuestion q, bool revealing) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth > 600;
      return GridView.count(
        crossAxisCount: wide ? 2 : 1,
        childAspectRatio: wide ? 4 : 5,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          for (var i = 0; i < q.options.length; i++)
            _OptionTile(
              text: q.options[i],
              color: _optionColors[i],
              icon: _optionIcons[i],
              dimmed: (revealing && i != q.correctIndex) || (_myChoice != null && _myChoice != i && !revealing),
              selected: _myChoice == i,
              onTap: widget.isHost || revealing ? null : () => _answer(i),
            ),
        ],
      );
    });
  }

  Widget _footer(ThemeData theme, bool revealing, LiveQuestion q) {
    if (widget.isHost) {
      return FilledButton(
        onPressed: _advancing ? null : _advance,
        child: Text(revealing ? (q.position == q.total ? 'Ver resultados' : 'Siguiente pregunta') : 'Revelar respuesta'),
      );
    }
    final String text;
    if (revealing) {
      text = _myChoice == null
          ? 'No respondiste'
          : (_myChoice == q.correctIndex ? '¡Correcto! +${_myPoints ?? 0}' : 'Incorrecto');
    } else {
      text = _myChoice == null ? 'Elige una respuesta' : 'Respuesta enviada…';
    }
    return Text(text, textAlign: TextAlign.center, style: theme.textTheme.titleLarge);
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.text,
    required this.color,
    required this.icon,
    required this.dimmed,
    required this.selected,
    this.onTap,
  });

  final String text;
  final Color color;
  final IconData icon;
  final bool dimmed;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: dimmed ? 0.35 : 1,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            decoration: selected
                ? BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white, width: 4))
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
