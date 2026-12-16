import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:material_ui/material_ui.dart';

class InvestorStartup extends StatefulWidget {
  const InvestorStartup({super.key, required this.initialize});

  final Future<Widget> Function() initialize;

  @override
  State<InvestorStartup> createState() => _InvestorStartupState();
}

class _InvestorStartupState extends State<InvestorStartup> {
  late Future<Widget> _startup = Future.sync(widget.initialize);

  @override
  Widget build(BuildContext context) => FutureBuilder<Widget>(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const MaterialApp(
          home: Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Starting Investor',
              ),
            ),
          ),
        );
      }
      if (snapshot.hasError) {
        return _StartupMessage(
          message:
              'Investor could not start. Check your connection and try again.',
          retry: () {
            final startup = Future<Widget>.sync(widget.initialize);
            setState(() {
              _startup = startup;
            });
          },
        );
      }
      return snapshot.requireData;
    },
  );
}

class InvestorConfigurationError extends StatelessWidget {
  const InvestorConfigurationError({super.key});

  @override
  Widget build(BuildContext context) => const _StartupMessage(
    message: 'This Investor build is unavailable. Contact support for access.',
  );
}

class _StartupMessage extends StatelessWidget {
  const _StartupMessage({required this.message, this.retry});

  final String message;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              if (retry != null)
                TextButton(onPressed: retry, child: Text(InvestorStrings.of(context).retry)),
            ],
          ),
        ),
      ),
    ),
  );
}
