import 'package:material_ui/material_ui.dart';
import 'app.dart';
import 'core/config.dart';
import 'features/access/data/broker_identity.dart';
import 'features/access/presentation/broker_auth_shell.dart';

Future<void> main()async{
  WidgetsFlutterBinding.ensureInitialized();
  try{
    AppConfig.parseOrigin(AppConfig.apiOrigin);
    final auth=await initializeBrokerFirebase();
    if(auth!=null){runApp(BrokerAuthShell(identity:BrokerIdentity.firebase(auth,AppConfig.apiOrigin)));return;}
  }catch(_){/* Fail closed; never log credentials or provider response bodies. */}
  runApp(const DealBrokerApp());
}
