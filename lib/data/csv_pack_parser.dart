import 'models.dart';

/// Formato del CSV (una pregunta por línea, separado por comas o punto y coma):
///
///   pregunta,opción A,opción B,opción C,opción D,índice correcto (1-4)
///
/// La primera línea se ignora si parece encabezado.
List<DraftQuestion> parseQuestionCsv(String content) {
  final lines = content
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  final result = <DraftQuestion>[];
  for (var i = 0; i < lines.length; i++) {
    final sep = lines[i].contains(';') ? ';' : ',';
    final cells = lines[i].split(sep).map((c) => c.trim()).toList();
    if (cells.length < 4) {
      throw FormatException('Línea ${i + 1}: se esperan al menos pregunta, 2 opciones y respuesta');
    }
    final correct = int.tryParse(cells.last);
    if (correct == null) {
      if (i == 0) continue; // encabezado
      throw FormatException('Línea ${i + 1}: la última columna debe ser un número');
    }
    final options = cells.sublist(1, cells.length - 1).where((c) => c.isNotEmpty).toList();
    if (options.length < 2 || options.length > 4) {
      throw FormatException('Línea ${i + 1}: entre 2 y 4 opciones');
    }
    if (correct < 1 || correct > options.length) {
      throw FormatException('Línea ${i + 1}: respuesta fuera de rango');
    }
    result.add(DraftQuestion(prompt: cells.first, options: options, correctIndex: correct - 1));
  }
  if (result.isEmpty) throw const FormatException('El archivo no tiene preguntas');
  return result;
}
