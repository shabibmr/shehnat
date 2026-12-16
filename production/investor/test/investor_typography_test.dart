import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main(){
  for(final mint in [false,true]){
    test('all financial headline and navigation roles use bundled fonts, mint=$mint',(){
      final theme=investorTheme(mint:mint);
      for(final style in [theme.textTheme.headlineMedium,theme.textTheme.titleMedium,
        theme.navigationRailTheme.selectedLabelTextStyle,
        theme.navigationRailTheme.unselectedLabelTextStyle]){
        expect(style?.fontFamily,anyOf('packages/shehnat_ui/Manrope','packages/shehnat_ui/Inter'));
      }
    });
    testWidgets('large-text summary retains exact cents, mint=$mint',(tester)async{
      tester.view.devicePixelRatio=1;
      tester.view.physicalSize=const Size(320,700);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme:investorTheme(mint:mint),
        home:Builder(builder:(context)=>MediaQuery(
          data:MediaQuery.of(context).copyWith(textScaler:const TextScaler.linear(2)),
          child:const Scaffold(body:SingleChildScrollView(child:ShehnatSummaryCard(
            title:'Recorded contributions',
            primary:ShehnatDisplayValue('Net capital',r'$90071992547412.93',numeric:true),
            metrics:[ShehnatDisplayValue('Recorded refunds',r'$0.05',numeric:true)],
          )))))));
      await tester.pumpAndSettle();
      expect(find.text(r'$90071992547412.93'),findsOneWidget);
      expect(find.text(r'$0.05'),findsOneWidget);
      final amount=tester.widget<Text>(find.text(r'$90071992547412.93'));
      expect(amount.style?.fontFamily,'packages/shehnat_ui/Manrope');
      expect(tester.takeException(),isNull);
    });
  }
}
