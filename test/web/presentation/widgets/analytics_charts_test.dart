import 'package:aidentification_app/web/presentation/widgets/analytics_charts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows quick and date ranges without day-count controls', (
    tester,
  ) async {
    final requestedRanges = <List<DateTime>>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalyticsChartsSection(
            loadDetections: (start, end) async {
              requestedRanges.add([start, end]);
              return [
                {'created_at': start.toIso8601String()},
                {'created_at': end.toIso8601String()},
              ];
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(_calendarDays(requestedRanges.last), 29);
    _expectWholeDay(requestedRanges.last);
    expect(find.text('Últimos'), findsNothing);
    expect(find.text('14'), findsNothing);
    expect(find.text('Aplicar'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Icons.insights_outlined), findsNothing);

    await tester.tap(find.text('7 días'));
    await tester.pump();
    expect(_calendarDays(requestedRanges.last), 6);
    _expectWholeDay(requestedRanges.last);

    await tester.tap(find.text('90 días'));
    await tester.pump();
    expect(_calendarDays(requestedRanges.last), 89);
    _expectWholeDay(requestedRanges.last);

    await tester.tap(find.text('Desde'));
    await tester.pumpAndSettle();
    expect(find.text('Selecciona la fecha inicial'), findsOneWidget);

    // La fecha elegida se aplica al confirmar, sin un segundo botón.
    final requests = requestedRanges.length;
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(requestedRanges.length, requests + 1);
    _expectWholeDay(requestedRanges.last);
  });
}

void _expectWholeDay(List<DateTime> range) {
  expect(range[0].hour, 0);
  expect(range[0].minute, 0);
  expect(range[1].hour, 23);
  expect(range[1].minute, 59);
}

int _calendarDays(List<DateTime> range) {
  final start = range[0];
  final end = range[1];
  return DateTime.utc(
    end.year,
    end.month,
    end.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
}
