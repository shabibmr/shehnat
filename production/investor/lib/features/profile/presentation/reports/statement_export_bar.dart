import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Collapsible UTC date-range CSV/PDF export controls matching Wallet statement.
class StatementExportBar extends StatefulWidget {
  const StatementExportBar({
    super.key,
    required this.filePrefix,
    required this.onExport,
  });

  final String filePrefix;
  final Future<List<int>> Function(String from, String through, String format)
  onExport;

  @override
  State<StatementExportBar> createState() => _StatementExportBarState();
}

class _StatementExportBarState extends State<StatementExportBar> {
  final _from = TextEditingController();
  final _through = TextEditingController();
  bool _invalidDates = false;
  bool _saving = false;
  String? _exportError;

  @override
  void dispose() {
    _from.dispose();
    _through.dispose();
    super.dispose();
  }

  Future<void> _download(String format) async {
    if (_saving) return;
    final from = isoFromTypedDate(_from.text);
    final through = isoFromTypedDate(_through.text);
    final period = StatementPeriod.parse(from, through);
    if (period == null) {
      setState(() => _invalidDates = true);
      return;
    }
    setState(() {
      _invalidDates = false;
      _saving = true;
      _exportError = null;
    });
    try {
      final bytes = await widget.onExport(period.from, period.through, format);
      if (!mounted) return;
      final name =
          '${widget.filePrefix}-${period.from}-${period.through}.$format';
      final location = await getSaveLocation(suggestedName: name);
      if (location == null || !mounted) return;
      await XFile.fromData(
        Uint8List.fromList(bytes),
        mimeType: format == 'pdf' ? 'application/pdf' : 'text/csv',
        name: name,
      ).saveTo(location.path);
    } on ApiException catch (error) {
      if (!mounted) return;
      final copy = InvestorStrings.of(context);
      setState(
        () => _exportError = error.code == 'statement_too_large'
            ? copy.thisPeriodIsTooLarge
            : copy.theStatementFileIsNot(safeSupportReference(error)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(
        () =>
            _exportError = InvestorStrings.of(context).statementFileUnavailable,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        title: Text(copy.infoStatementDownloads),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.only(top: ShehnatSpace.space1),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShehnatCallout(message: copy.theFileIsTheServer),
          const SizedBox(height: ShehnatSpace.space2),
          TextField(
            key: Key('${widget.filePrefix}-export-from'),
            controller: _from,
            decoration: InputDecoration(
              labelText: copy.fromDay,
              hintText: copy.ddMmYyyy,
            ),
          ),
          const SizedBox(height: ShehnatSpace.space2),
          TextField(
            key: Key('${widget.filePrefix}-export-through'),
            controller: _through,
            decoration: InputDecoration(
              labelText: copy.throughDay,
              hintText: copy.ddMmYyyy,
              errorMaxLines: 4,
              errorText: _invalidDates ? copy.invalidPeriod : null,
            ),
          ),
          if (_exportError != null) ...[
            const SizedBox(height: ShehnatSpace.space2),
            InvestorNotice(message: _exportError!),
          ],
          const SizedBox(height: ShehnatSpace.space2),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              ShehnatButton(
                label: copy.downloadCsv,
                illustration: ShehnatArt.documents,
                variant: ShehnatButtonVariant.secondary,
                onPressed: _saving ? null : () => _download('csv'),
              ),
              ShehnatButton(
                label: copy.downloadPdf,
                illustration: ShehnatArt.documents,
                variant: ShehnatButtonVariant.secondary,
                onPressed: _saving ? null : () => _download('pdf'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
