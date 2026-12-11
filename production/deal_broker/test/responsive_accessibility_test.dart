import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_deal_broker/app.dart';
import 'package:shehnat_deal_broker/features/access/domain/access_repository.dart';
class _Approved implements AccessRepository {
  const _Approved();
  @override Future<BrokerAccess> currentAccess()async=>BrokerAccess.approved;
}
void main(){
  for(final size in [const Size(360,800),const Size(840,900),const Size(1440,900)]){
    testWidgets('workspace RTL and navigation at ${size.width}',(tester)async{
      tester.view.physicalSize=size;
      tester.view.devicePixelRatio=1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const DealBrokerApp(repository:_Approved()));
      await tester.pumpAndSettle();
      expect(find.byType(size.width>=840?NavigationRail:NavigationBar),findsOneWidget);
      await tester.tap(find.text('العربية'));await tester.pumpAndSettle();
      expect(Directionality.of(tester.element(find.byType(AppBar))),TextDirection.rtl);
      expect(tester.takeException(),isNull);
      await tester.tap(find.text('English'));await tester.pumpAndSettle();
      expect(Directionality.of(tester.element(find.byType(AppBar))),TextDirection.ltr);
    });
  }
  testWidgets('locked access has readable retry and semantics',(tester)async{
    final handle=tester.ensureSemantics();addTearDown(handle.dispose);
    await tester.pumpWidget(const DealBrokerApp());await tester.pumpAndSettle();
    expect(find.text('Retry'),findsOneWidget);
    expect(find.bySemanticsLabel('Retry'),findsWidgets);
    expect(find.byType(NavigationBar),findsNothing);
    expect(tester.takeException(),isNull);
  });
}
