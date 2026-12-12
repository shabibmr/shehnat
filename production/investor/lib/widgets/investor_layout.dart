import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Shared scrollable content frame. Keep scale and direction inherited.
class InvestorContent extends StatelessWidget {
  const InvestorContent({super.key,required this.child,this.storageKey});
  final Widget child;
  final Key? storageKey;
  @override
  Widget build(BuildContext context)=>SafeArea(
    child:LayoutBuilder(builder:(context,box){
      final padding=box.maxWidth<400?ShehnatSpace.space2:ShehnatSpace.space3;
      return ListView(key:storageKey,padding:EdgeInsetsDirectional.fromSTEB(padding,padding,padding,padding),
        children:[Center(child:ConstrainedBox(
          constraints:const BoxConstraints(maxWidth:720),
          child:SizedBox(width:double.infinity,child:child),
        ))]);
    }),
  );
}
