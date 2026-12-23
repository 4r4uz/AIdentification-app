import 'package:aidentification_app/web/presentation/widgets/panel_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('aplica un filtro y permite quitarlo', (tester) async {
    var value = 'all';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PanelToolbar(
              search: const SizedBox.shrink(),
              resultLabel: '3 resultados',
              filters: [
                PanelFilter<String>(
                  label: 'Estado',
                  value: value,
                  defaultValue: 'all',
                  options: const {'all': 'Todos', 'active': 'Activas'},
                  onChanged: (next) => setState(() => value = next),
                ),
              ],
              activeFilters: [
                if (value != 'all')
                  (
                    label: 'Activas',
                    onRemove: () => setState(() => value = 'all'),
                  ),
              ],
              onClear: () => setState(() => value = 'all'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Limpiar todo'), findsNothing);
    await tester.tap(find.text('Estado'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activas'));
    await tester.pumpAndSettle();
    expect(value, 'active');
    expect(find.text('Estado: Activas'), findsOneWidget);

    await tester.tap(find.byTooltip('Quitar filtro'));
    await tester.pumpAndSettle();
    expect(value, 'all');
    expect(find.text('Estado'), findsOneWidget);
    expect(find.text('Limpiar todo'), findsNothing);
  });

  testWidgets('los gráficos admiten listas vacías y valores en cero', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PanelBarList(entries: [], unit: 'registros'),
              PanelMeterList(
                entries: [(label: 'Con foto', value: 0, total: 0)],
              ),
              PanelSegmentedBar(segments: []),
              SizedBox(
                height: 120,
                child: PanelColumnChart(
                  unit: 'registros',
                  entries: [(label: 'Ene', detail: 'Ene 2026', value: 0)],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Sin datos todavía.'), findsNWidgets(2));
    expect(find.text('0 de 0'), findsOneWidget);
  });

  testWidgets('Las barras no se desbordan de una tarjeta baja', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PanelCard(
            title: 'Preguntas por categoría',
            height: 160,
            child: PanelBarList(
              unit: 'preguntas',
              entries: [
                for (var i = 1; i <= 8; i++) PanelBarEntry('Categoría $i', i),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
