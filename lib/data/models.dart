enum RoomStatus { lobby, question, reveal, finished }

class Room {
  Room({
    required this.id,
    required this.code,
    required this.hostId,
    required this.packId,
    required this.status,
    this.currentPosition,
  });

  final String id;
  final String code;
  final String hostId;
  final String packId;
  final RoomStatus status;
  final int? currentPosition;

  factory Room.fromMap(Map<String, dynamic> m) => Room(
        id: m['id'] as String,
        code: m['code'] as String,
        hostId: m['host_id'] as String,
        packId: m['pack_id'] as String,
        status: RoomStatus.values.byName(m['status'] as String),
        currentPosition: m['current_position'] as int?,
      );
}

class Player {
  Player({required this.userId, required this.nickname, required this.score});

  final String userId;
  final String nickname;
  final int score;

  factory Player.fromMap(Map<String, dynamic> m) => Player(
        userId: m['user_id'] as String,
        nickname: m['nickname'] as String,
        score: m['score'] as int,
      );
}

class QuestionPack {
  QuestionPack({required this.id, required this.title, required this.isPublic});

  final String id;
  final String title;
  final bool isPublic;

  factory QuestionPack.fromMap(Map<String, dynamic> m) => QuestionPack(
        id: m['id'] as String,
        title: m['title'] as String,
        isPublic: m['owner_id'] == null,
      );
}

class LiveQuestion {
  LiveQuestion({
    required this.id,
    required this.position,
    required this.total,
    required this.prompt,
    required this.options,
    required this.timeLimitSeconds,
    required this.startedAt,
    this.correctIndex,
  });

  final String id;
  final int position;
  final int total;
  final String prompt;
  final List<String> options;
  final int timeLimitSeconds;
  final DateTime startedAt;

  /// Solo viene en la fase de "reveal".
  final int? correctIndex;

  factory LiveQuestion.fromMap(Map<String, dynamic> m) => LiveQuestion(
        id: m['id'] as String,
        position: m['question_number'] as int,
        total: m['total'] as int,
        prompt: m['prompt'] as String,
        options: (m['options'] as List).cast<String>(),
        timeLimitSeconds: m['time_limit_seconds'] as int,
        startedAt: DateTime.parse(m['started_at'] as String),
        correctIndex: m['correct_index'] as int?,
      );
}

class DraftQuestion {
  DraftQuestion({required this.prompt, required this.options, required this.correctIndex});

  final String prompt;
  final List<String> options;
  final int correctIndex;
}
