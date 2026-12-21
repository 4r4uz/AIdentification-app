import 'package:aidentification_app/web/presentation/widgets/analytics_charts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('loads quick and custom day ranges', (tester) async {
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

    expect(_calendarDays(requestedRanges.last), 6);
    _expectWholeDay(requestedRanges.last);

    await tester.tap(find.text('30 días'));
    await tester.pump();
    expect(_calendarDays(requestedRanges.last), 29);
    _expectWholeDay(requestedRanges.last);

    await tester.enterText(find.byType(TextField), '45');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Aplicar'));
    await tester.pump();
    expect(_calendarDays(requestedRanges.last), 44);
    _expectWholeDay(requestedRanges.last);

    await tester.enterText(find.byType(TextField), '120');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Aplicar'));
    await tester.pumpAndSettle();
    expect(_calendarDays(requestedRanges.last), 119);
    _expectWholeDay(requestedRanges.last);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            RegExp(r'^\d{2}/\d{2}$').hasMatch(widget.data ?? ''),
      ),
      findsWidgets,
    );

    await tester.enterText(find.byType(TextField), '1');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Aplicar'));
    await tester.pumpAndSettle();
    expect(_calendarDays(requestedRanges.last), 0);
    _expectWholeDay(requestedRanges.last);
    expect(find.text('00:00'), findsNothing);

    await tester.tap(find.text('Desde'));
    await tester.pumpAndSettle();
    expect(find.text('Selecciona la fecha inicial'), findsOneWidget);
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
