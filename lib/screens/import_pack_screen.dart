import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/csv_pack_parser.dart';
import '../data/models.dart';
import '../data/trivia_repository.dart';

/// Solo en Windows: crea un pack de preguntas a partir de un CSV del disco.
class ImportPackScreen extends StatefulWidget {
  const ImportPackScreen({super.key, required this.repo});

  final TriviaRepository repo;

  @override
  State<ImportPackScreen> createState() => _ImportPackScreenState();
}

class _ImportPackScreenState extends State<ImportPackScreen> {
  final _title = TextEditingController();
  List<DraftQuestion>? _questions;
  String? _fileName;
  String? _error;
  bool _saving = false;

  Future<void> _pickFile() async {
    const group = XTypeGroup(label: 'CSV', extensions: ['csv', 'txt']);
    final file = await openFile(acceptedTypeGroups: [group]);
    if (file == null) return;
    try {
      final questions = parseQuestionCsv(await file.readAsString());
      setState(() {
        _questions = questions;
        _fileName = file.name;
        _error = null;
        if (_title.text.isEmpty) _title.text = file.name.replaceAll(RegExp(r'\.\w+$'), '');
      });
    } on FormatException catch (e) {
      setState(() {
        _questions = null;
        _error = e.message;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.repo.createPack(_title.text.trim(), _questions!);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final questions = _questions;
    return Scaffold(
      appBar: AppBar(title: const Text('Importar preguntas')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('Formato: pregunta, opción A, opción B, opción C, opción D, número de la correcta (1-4)'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.folder_open),
            label: Text(_fileName ?? 'Elegir archivo CSV…'),
            onPressed: _pickFile,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (questions != null) ...[
            const SizedBox(height: 16),
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Nombre del pack')),
            const SizedBox(height: 16),
            for (final q in questions)
              ListTile(
                title: Text(q.prompt),
                subtitle: Text(q.options.indexed
                    .map((e) => e.$1 == q.correctIndex ? '✔ ${e.$2}' : e.$2)
                    .join('  ·  ')),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _title.text.trim().isEmpty ? null : _save,
              child: Text('Guardar ${questions.length} preguntas'),
            ),
          ],
        ],
      ),
    );
  }
}
