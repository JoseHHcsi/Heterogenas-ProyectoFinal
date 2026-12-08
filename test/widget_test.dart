import 'package:flutter_test/flutter_test.dart';
import 'package:trivia_party/data/csv_pack_parser.dart';
import 'package:trivia_party/main.dart';

void main() {
  testWidgets('sin credenciales muestra el aviso de configuración', (tester) async {
    await tester.pumpWidget(const TriviaPartyApp());
    expect(find.textContaining('Falta configurar Supabase'), findsOneWidget);
  });

  group('parseQuestionCsv', () {
    test('lee preguntas e ignora el encabezado', () {
      final qs = parseQuestionCsv(
        'pregunta,a,b,c,d,correcta\n'
        '¿2+2?,3,4,5,6,2\n'
        '¿Capital de Francia?;Roma;París;2\n',
      );
      expect(qs, hasLength(2));
      expect(qs[0].options, ['3', '4', '5', '6']);
      expect(qs[0].correctIndex, 1);
      expect(qs[1].options, ['Roma', 'París']);
      expect(qs[1].correctIndex, 1);
    });

    test('rechaza una respuesta fuera de rango', () {
      expect(() => parseQuestionCsv('¿x?,a,b,5'), throwsFormatException);
    });
  });
}
