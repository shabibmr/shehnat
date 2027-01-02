import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/documents/pick_file.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../data/kyc_repository.dart';
import '../domain/kyc_data.dart';
import '../domain/kyc_renewal.dart';

/// Renewal of an approved ID. Hidden until the server has a date or a renewal
/// to show; the server alone decides whether one can be submitted.
class KycRenewalSection extends StatefulWidget {
  const KycRenewalSection({super.key, required this.api});
  final InvestorApi api;

  @override
  State<KycRenewalSection> createState() => _KycRenewalSectionState();
}

class _KycRenewalSectionState extends State<KycRenewalSection> {
  late final _repository = KycRepository(widget.api);
  final _idNumber = TextEditingController();
  final _expiry = TextEditingController();
  final _evidence = <String, KycEvidence>{};
  KycRenewal? _renewal;
  String? _idType, _error;
  bool _open = false, _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _idNumber.dispose();
    _expiry.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final renewal = await _repository.renewal();
      if (!mounted) return;
      setState(() {
        _renewal = renewal;
        for (final file in renewal.prepared.values) {
          _evidence.putIfAbsent(file.type, () => file);
        }
      });
    } catch (_) {
      // The verification status above stays usable without this section.
      if (mounted) setState(() => _renewal = null);
    }
  }

  Future<void> _run(String failure, Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error) ?? failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _message(Object error) {
    const copy = InvestorStrings();
    if (error is ArgumentError) return copy.selectAPdfJpegOr;
    return switch (error is ApiException ? error.code : '') {
      'id_expired' => copy.thisIdHasExpired,
      'id_expiry_not_later' => copy.renewalDateNotLater,
      'invalid_id_expiry_date' => copy.enterTheIdExpiryDate,
      _ => null,
    };
  }

  Future<void> _pick(String type) =>
      _run(InvestorStrings.of(context).renewalUploadFailed, () async {
        final pick = context.read<PickFile?>() ?? openFile;
        final file = await pick(
          acceptedTypeGroups: [
            XTypeGroup(
              label: InvestorStrings.of(context).pdfAndImages,
              extensions: const ['pdf', 'jpg', 'jpeg', 'png'],
              mimeTypes: const ['application/pdf', 'image/jpeg', 'image/png'],
              uniformTypeIdentifiers: const [
                'com.adobe.pdf',
                'public.jpeg',
                'public.png',
              ],
            ),
          ],
        );
        if (file == null) return;
        // Refuse a large file before reading it into memory.
        if (await file.length() > 5 * 1024 * 1024) {
          throw ArgumentError('File size');
        }
        final saved = await _repository.upload(
          type,
          file.name,
          await file.readAsBytes(),
        );
        if (mounted) setState(() => _evidence[type] = saved);
      });

  Future<void> _submit() {
    final copy = InvestorStrings.of(context);
    final draft = KycRenewalDraft(
      idType: _idType,
      idNumber: _idNumber.text,
      idExpiryDate: isoFromTypedDate(_expiry.text),
      evidence: _evidence,
    );
    final problem = draft.validate(DateTime.now());
    if (problem != null) {
      setState(() => _error = problem);
      return Future.value();
    }
    return _run(copy.renewalNotConfirmed, () async {
      try {
        await _repository.submitRenewal(draft.payload());
        _open = false;
        _evidence.clear();
      } finally {
        // An unclear answer is settled by what the server recorded.
        await _load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final renewal = _renewal;
    if (renewal == null ||
        (renewal.idExpiryDate == null && renewal.status == null)) {
      return const SizedBox.shrink();
    }
    final now = DateTime.now();
    final message = switch (renewal.status) {
      'submitted' || 'under_review' => copy.renewalInReview,
      'returned' || 'rejected' => copy.renewalRefused,
      _ when renewal.isExpired(now) => copy.renewalExpired,
      _ when renewal.isDue(now) => copy.renewalDue,
      _ => null,
    };
    final date = renewal.idExpiryDate;
    return InvestorCompactPanel(
      title: copy.renewalTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (date != null)
            StatusLine(
              label: copy.renewalIdValidUntil(formatDateText(date)),
              tone: renewal.isExpired(now)
                  ? StatusTone.danger
                  : renewal.isDue(now)
                  ? StatusTone.warning
                  : StatusTone.success,
            ),
          if (message != null) Text(message),
          if (renewal.decisionReason case final reason?)
            InvestorNotice(
              message: reason,
              tone: ShehnatCalloutTone.attention,
            ),
          if (_error case final error?)
            InvestorNotice(
              key: const Key('renewal-error'),
              message: error,
              tone: ShehnatCalloutTone.error,
            ),
          if (_busy) const InvestorLoading(showLabel: false),
          if (renewal.canSubmit && renewal.needsAction(now) && !_open)
            ScreenButton(
              label: copy.renewalStart,
              illustration: ShehnatArt.verification,
              onPressed: () => setState(() => _open = true),
            ),
          if (renewal.canSubmit && _open) ..._form(copy),
        ],
      ),
    );
  }

  List<Widget> _form(InvestorStrings copy) => [
    Text(copy.renewalGuide),
    if (_renewal!.prepared.isNotEmpty) Text(copy.renewalPrepared),
    const SizedBox(height: ShehnatSpace.space2),
    DropdownButtonFormField<String>(
      initialValue: _idType,
      isExpanded: true,
      decoration: InputDecoration(labelText: copy.identityDocumentType),
      items: [
        for (final type in KycRenewalDraft.idTypes)
          DropdownMenuItem(value: type, child: Text(copy.idTypeLabel(type))),
      ],
      onChanged: _busy ? null : (v) => setState(() => _idType = v),
    ),
    const SizedBox(height: ShehnatSpace.space2),
    TextField(
      controller: _idNumber,
      enabled: !_busy,
      maxLength: 200,
      decoration: InputDecoration(
        labelText: copy.identificationNumber,
        counterText: '',
      ),
    ),
    const SizedBox(height: ShehnatSpace.space2),
    TextField(
      controller: _expiry,
      enabled: !_busy,
      maxLength: 10,
      decoration: InputDecoration(
        labelText: copy.idExpiryDateDdMm,
        counterText: '',
      ),
    ),
    const SizedBox(height: ShehnatSpace.space2),
    for (final (type, label) in [
      ('photo_id', copy.photoIdentification),
      ('proof_of_address', copy.proofOfAddress),
    ]) ...[
      if (_evidence[type] case final file?)
        Text(copy.scanned(label, file.filename)),
      ScreenButton(
        label: copy.upload(label),
        variant: ShehnatButtonVariant.secondary,
        onPressed: _busy ? null : () => _pick(type),
      ),
    ],
    ScreenButton(
      label: copy.renewalSubmit,
      illustration: ShehnatArt.documents,
      onPressed: _busy ? null : _submit,
    ),
  ];
}
