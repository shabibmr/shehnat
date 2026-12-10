import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/session/token_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(BlocProvider(
    create: (_) => SessionBloc(SecureTokenStore()),
    child: const ShehnatInvestorApp(),
  ));
}
