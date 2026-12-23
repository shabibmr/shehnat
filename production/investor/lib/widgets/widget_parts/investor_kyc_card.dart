part of '../kyc_required.dart';

class InvestorKycCard extends StatelessWidget {
  const InvestorKycCard({
    super.key,
    required this.title,
    required this.body,
    required this.action,
    required this.onPressed,
  });
  final String title, body, action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ShehnatSpace.space1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: ShehnatFitText(
              title,
              style: theme.titleLarge,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 4),
          Text(body, style: theme.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: ShehnatSpace.space2),
          ShehnatButton(label: action, onPressed: onPressed),
        ],
      ),
    );
  }
}
