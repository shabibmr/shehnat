import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// A statement's days, both ends included. It opens on the month to date.
final class PeriodDays {
  const PeriodDays(this.from, this.to);

  /// Statement days are UTC.
  factory PeriodDays.monthToDate() {
    final now = DateTime.now().toUtc();
    return PeriodDays(
      DateTime(now.year, now.month),
      DateTime(now.year, now.month, now.day),
    );
  }

  final DateTime from, to;

  static String _iso(DateTime date) => date.toIso8601String().split('T').first;
  String get fromIso => _iso(from);
  String get toIso => _iso(to);

  /// Whether a server instant falls on one of these UTC days.
  bool contains(String instant) {
    final day = instant.split('T').first;
    return day.compareTo(fromIso) >= 0 && day.compareTo(toIso) <= 0;
  }
}

/// From and To, each opening a calendar.
class PeriodBar extends StatelessWidget {
  const PeriodBar({super.key, required this.period, required this.onChanged});
  final PeriodDays period;
  final ValueChanged<PeriodDays> onChanged;

  Future<void> _pick(BuildContext context, {required bool from}) async {
    final today = PeriodDays.monthToDate().to;
    final picked = await showDatePicker(
      context: context,
      initialDate: from ? period.from : period.to,
      firstDate: DateTime(2000),
      lastDate: today,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked == null) return;
    // The other end follows, so the period never runs backwards.
    onChanged(
      from
          ? PeriodDays(picked, period.to.isBefore(picked) ? picked : period.to)
          : PeriodDays(
              period.from.isAfter(picked) ? picked : period.from,
              picked,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    Widget field(Key key, String label, DateTime date, {required bool from}) =>
        Expanded(
          child: InkWell(
            key: key,
            onTap: () => _pick(context, from: from),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                isDense: true,
                suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
              ),
              child: Text(formatDateText(date.toIso8601String())),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        spacing: ShehnatSpace.space2,
        children: [
          field(
            const Key('statement-period-from'),
            copy.periodFrom,
            period.from,
            from: true,
          ),
          field(
            const Key('statement-period-to'),
            copy.periodTo,
            period.to,
            from: false,
          ),
        ],
      ),
    );
  }
}

/// CSV and PDF downloads of the period, for the app bar.
class StatementExportMenu extends StatefulWidget {
  const StatementExportMenu({
    super.key,
    required this.filePrefix,
    required this.period,
    required this.onExport,
    required this.onError,
    this.enabled = true,
  });

  final String filePrefix;
  final PeriodDays period;
  final Future<List<int>> Function(String from, String through, String format)
  onExport;

  /// Null clears an earlier message.
  final ValueChanged<String?> onError;
  final bool enabled;

  @override
  State<StatementExportMenu> createState() => _StatementExportMenuState();
}

class _StatementExportMenuState extends State<StatementExportMenu> {
  bool _saving = false;

  Future<void> _download(String format) async {
    if (_saving) return;
    final from = widget.period.fromIso, through = widget.period.toIso;
    widget.onError(null);
    setState(() => _saving = true);
    try {
      final bytes = await widget.onExport(from, through, format);
      if (!mounted) return;
      final name = '${widget.filePrefix}-$from-$through.$format';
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
      widget.onError(
        error.code == 'statement_too_large'
            ? copy.thisPeriodIsTooLarge
            : copy.theStatementFileIsNot(safeSupportReference(error)),
      );
    } catch (_) {
      if (!mounted) return;
      widget.onError(InvestorStrings.of(context).statementFileUnavailable);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return PopupMenuButton<String>(
      key: const Key('statement-export'),
      tooltip: copy.infoStatementDownloads,
      icon: const Icon(Icons.file_download_outlined),
      enabled: widget.enabled && !_saving,
      onSelected: _download,
      itemBuilder: (_) => [
        PopupMenuItem(value: 'csv', child: Text(copy.downloadCsv)),
        PopupMenuItem(value: 'pdf', child: Text(copy.downloadPdf)),
      ],
    );
  }
}

/// A figure at the bottom right, under a statement table.
class StatementTotalTile extends StatelessWidget {
  const StatementTotalTile({super.key, required this.tile});
  final Widget tile;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: FractionallySizedBox(widthFactor: 0.6, child: tile),
  );
}
