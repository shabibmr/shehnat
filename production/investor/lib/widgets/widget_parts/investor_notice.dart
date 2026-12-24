part of '../investor_feedback.dart';

class InvestorNotice extends StatelessWidget {
  const InvestorNotice({
    super.key,
    this.lead,
    required this.message,
    this.tone = ShehnatCalloutTone.info,
  });
  final String? lead;
  final String message;
  final ShehnatCalloutTone tone;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: ShehnatCallout(lead: lead, message: message, tone: tone),
  );
}
