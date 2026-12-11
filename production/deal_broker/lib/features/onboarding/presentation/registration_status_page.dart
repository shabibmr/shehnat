import 'package:material_ui/material_ui.dart';
import '../data/onboarding_repository.dart';
import '../domain/registration.dart';

/// Read-only registration status screen; parent must provide a session-scoped
/// repository and remount on account changes.
class RegistrationStatusPage extends StatefulWidget {
  const RegistrationStatusPage({super.key, required this.repository});
  final OnboardingRepository repository;
  @override
  State<RegistrationStatusPage> createState() => _RegistrationStatusPageState();
}

class _RegistrationStatusPageState extends State<RegistrationStatusPage> {
  late Future<List<RegistrationApplication>> _applications;
  @override
  void initState() {
    super.initState();
    _applications = widget.repository.applications();
  }
  @override
  void didUpdateWidget(covariant RegistrationStatusPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _applications = widget.repository.applications();
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Registration status')),
    body: FutureBuilder<List<RegistrationApplication>>(
      key: ObjectKey(widget.repository),
      future: _applications,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(child: FilledButton(
            onPressed: () => setState(() => _applications = widget.repository.applications()),
            child: const Text('Unable to load. Retry'),
          ));
        }
        final items = snapshot.data!;
        if (items.isEmpty) return const Center(child: Text('No applications'));
        return ListView(children: [
          for (final app in items)
            ListTile(
              title: Text(app.type.replaceAll('_', ' ')),
              subtitle: Text([app.status.replaceAll('_', ' '),
                if (app.reason != null) app.reason!,
                if (app.finalRejection) 'Rejected. Only the owner can reopen.',
                if (app.editable) 'Available for submission or correction.',
              ].join('\n')),
            ),
        ]);
      },
    ),
  );
}
