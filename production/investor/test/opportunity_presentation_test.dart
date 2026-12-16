import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/trade_art.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/features/discovery/presentation/opportunity_widgets.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start,click;

void main(){
  test('decorative mapping uses whole words and explicit category',(){
    expect(commodityDimension('Organic rice'),InvestorDimension.grains);
    expect(commodityDimension('Green tea'),InvestorDimension.coffeeTea);
    expect(commodityDimension('Red lentils'),InvestorDimension.pulses);
    expect(commodityDimension('Fabric rolls'),InvestorDimension.textiles);
    expect(commodityDimension('Cardamom'),InvestorDimension.spices);
    expect(commodityDimension('Cooking oil'),InvestorDimension.oils);
    expect(commodityDimension('Fresh mangoes'),InvestorDimension.fruit);
    expect(commodityDimension('Steak and boiler components'),isNull);
    expect(commodityDimension('Rice',categoryName:'Textiles'),InvestorDimension.textiles);
  });
  test('exact ratio preserves unavailable versus zero',(){
    expect(fundingBasisPoints('0','100000'),0);
    expect(fundingBasisPoints('20000','100000'),2000);
    expect(fundingBasisPoints('1','3'),3333);
    expect(fundingBasisPoints('9007199254740993','9007199254740994'),9999);
    expect(fundingBasisPoints('100001','100000'),isNull);
    expect(fundingBasisPoints('0','0'),isNull);
  });
  testWidgets('compact filter cancel and explicit funding read',(tester)async{
    final f=InvestorFixture();
    final router=await start(tester,f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    final before=f.discoveryQueries.length;
    await click(tester,'Search and filters');
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(f.discoveryQueries.length,before);
    expect(find.text('Current funding not yet loaded'),findsOneWidget);
    expect(find.byType(OpportunityFunding),findsNothing);
    await click(tester,'View current funding');
    expect(find.byType(OpportunityFunding),findsOneWidget);
    expect(tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact))
      .any((w)=>w.label=='Funds raised'&&w.cents=='20000'),isTrue);
    await click(tester,'Hide current funding');
    expect(find.text('Current funding not yet loaded'),findsOneWidget);
    expect(f.postedKeys,isEmpty);
  });
  testWidgets('direct detail retains approved revision and unsupported disclosure limits',(tester)async{
    final f=InvestorFixture();
    final router=await start(tester,f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(find.text('Approved terms reference: version-1'),findsOneWidget);
    expect(find.byType(OpportunityRoute),findsOneWidget);
    await click(tester,'Buyer and seller information');
    expect(find.text('Approved counterparty details are not available in this investor disclosure.'),findsOneWidget);
    await click(tester,'Shipment documents');
    expect(find.text('No authorized shipment document preview or download is available in this view.'),findsOneWidget);
    expect(f.postedKeys,isEmpty);
  });
  testWidgets('paired route and exact amount wrap at 320 and 200 percent RTL',(tester)async{
    await tester.pumpWidget(MaterialApp(theme:shehnatTheme(),home:Scaffold(body:Center(child:SizedBox(width:320,
      child:MediaQuery(data:const MediaQueryData(textScaler:TextScaler.linear(2)),
        child:Directionality(textDirection:TextDirection.rtl,
          child:SingleChildScrollView(child:Column(children:const [
            OpportunityRoute(origin:'India',destination:'United Arab Emirates'),
            OpportunityMinimumCycle(cents:'9007199254740993',days:45),
            OpportunityFunding(raised:null,target:'100000'),
          ])))))))));
    expect(find.text('India'),findsOneWidget);
    expect(find.text('United Arab Emirates'),findsOneWidget);
    expect(find.text(r'$90071992547409.93'),findsOneWidget);
    expect(find.text('Funding progress unavailable'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
