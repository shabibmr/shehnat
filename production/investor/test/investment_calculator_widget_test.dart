import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/features/participation/presentation/investment_calculator.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'investment_calculator_test.dart' show detailJson, fundingJson;

void main() {
  testWidgets('calculator typing, shortcuts and loss scenario on mobile', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final cubit = InvestmentCalculatorCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: Scaffold(body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: BlocProvider.value(
          value: cubit,
          child: InvestmentCalculator(
            detail: ListingDetail.fromJson(detailJson()),
            funding: CurrentFundingAllocation.fromJson(fundingJson()),
          ),
        ),
      )),
    ));
    final field = find.byKey(const Key('calculator-amount'));
    await tester.enterText(field, '10000');
    await tester.pumpAndSettle();
    expect(find.text(r'$11,128.00'), findsOneWidget);
    expect(find.text('11.28%'), findsOneWidget);
    final preset = find.text(r'$25,000.00');
    await tester.ensureVisible(preset);
    await tester.tap(preset);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '25000.00');
    expect(cubit.state.amount, '25000.00');
    expect(find.text(r'$27,820.00'), findsOneWidget);
    expect(find.text('20% trading loss'), findsNothing);
    await tester.ensureVisible(find.text('How it’s worked out'));
    await tester.tap(find.text('How it’s worked out'));
    await tester.pumpAndSettle();
    final loss = find.text('20% trading loss');
    await tester.ensureVisible(loss);
    await tester.tap(loss);
    await tester.pumpAndSettle();
    expect(find.text('-20.00%'), findsOneWidget);
    // The headline stays the expected trade.
    expect(tester.widget<Text>(find.byKey(const Key('calculator-return'))).data,
        r'$27,820.00');
    // Loss and profit stay side by side whichever scenario is selected.
    final both = tester.widgetList<ShehnatMetricGroup>(find.byType(ShehnatMetricGroup))
        .expand((group) => group.items)
        .where((item) => item.label.startsWith('If sales')).toList();
    expect([for (final item in both) (item.value, item.metadata)],
        [(r'$2,820.00', 'Profit'), (r'-$5,000.00', 'Loss')]);
    expect(find.text(r'$20,000.00'), findsWidgets);
    await tester.ensureVisible(field);
    await tester.enterText(field, '40000.01');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calculator-return')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
