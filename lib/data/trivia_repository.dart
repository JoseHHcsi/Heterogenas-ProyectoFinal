import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

/// Todas las llamadas a Supabase pasan por aquí.
class TriviaRepository {
  TriviaRepository(this._client);

  final SupabaseClient _client;

  String get userId => _client.auth.currentUser!.id;

  Future<List<QuestionPack>> fetchPacks() async {
    final rows = await _client.from('question_packs').select().order('created_at');
    return rows.map(QuestionPack.fromMap).toList();
  }

  Future<Room> createRoom(String packId) async {
    final row = await _client.rpc('create_room', params: {'p_pack': packId});
    return Room.fromMap(row as Map<String, dynamic>);
  }

  Future<Room> joinRoom(String code, String nickname) async {
    final row = await _client.rpc('join_room', params: {'p_code': code, 'p_nickname': nickname});
    return Room.fromMap(row as Map<String, dynamic>);
  }

  /// Ojo: los builders de Supabase son perezosos; la petición solo se envía
  /// al hacer `await`, por eso no se puede devolver el builder directamente.
  Future<Room> advanceRoom(String roomId) async {
    final row = await _client.rpc('advance_room', params: {'p_room': roomId});
    return Room.fromMap(row as Map<String, dynamic>);
  }

  Future<LiveQuestion?> currentQuestion(String roomId) async {
    final rows = await _client.rpc('get_current_question', params: {'p_room': roomId}) as List;
    if (rows.isEmpty) return null;
    return LiveQuestion.fromMap(rows.first as Map<String, dynamic>);
  }

  /// Devuelve los puntos obtenidos.
  Future<int> submitAnswer(String roomId, int choice) async {
    final row = await _client.rpc('submit_answer', params: {'p_room': roomId, 'p_choice': choice});
    return (row as Map<String, dynamic>)['points'] as int;
  }

  /// Cambios en vivo de la sala (Supabase Realtime).
  Stream<Room> watchRoom(String roomId) => _client
      .from('rooms')
      .stream(primaryKey: ['id'])
      .eq('id', roomId)
      .where((rows) => rows.isNotEmpty)
      .map((rows) => Room.fromMap(rows.first));

  /// Jugadores y puntajes en vivo, ordenados por puntaje.
  Stream<List<Player>> watchPlayers(String roomId) => _client
      .from('room_players')
      .stream(primaryKey: ['room_id', 'user_id'])
      .eq('room_id', roomId)
      .map((rows) => rows.map(Player.fromMap).toList()
        ..sort((a, b) => b.score.compareTo(a.score)));

  Future<QuestionPack> createPack(String title, List<DraftQuestion> questions) async {
    final pack = await _client
        .from('question_packs')
        .insert({'title': title, 'owner_id': userId})
        .select()
        .single();
    final packId = pack['id'] as String;
    await _client.from('questions').insert([
      for (var i = 0; i < questions.length; i++)
        {
          'pack_id': packId,
          'position': i + 1,
          'prompt': questions[i].prompt,
          'options': questions[i].options,
          'correct_index': questions[i].correctIndex,
        }
    ]);
    return QuestionPack.fromMap(pack);
  }
}
