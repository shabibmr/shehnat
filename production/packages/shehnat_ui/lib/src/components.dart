import 'fit_text.dart';
import 'illustrations.dart';

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

const _numbers = [FontFeature.tabularFigures()];

String _displayMoney(String currency, String amount) => currency == 'USD'
    ? (amount.startsWith('-') ? r'-$' + amount.substring(1) : r'$' + amount)
    : '$currency $amount';
TextStyle? _numberStyle(BuildContext c) =>
    Theme.of(c).textTheme.bodyLarge
        ?.copyWith(fontFeatures: _numbers, fontWeight: FontWeight.w600);

enum ShehnatButtonVariant { primary, secondary, ghost, danger, signature }

class ShehnatButton extends StatelessWidget {
  const ShehnatButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ShehnatButtonVariant.primary,
    this.loading = false,
    this.illustration,
  });
  final String label;
  final ShehnatArt? illustration;
  final VoidCallback? onPressed;
  final ShehnatButtonVariant variant;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final active = onPressed != null && !loading;
    final (bg, fg) = switch (variant) {
      ShehnatButtonVariant.primary => (t.primary, t.onPrimary),
      ShehnatButtonVariant.danger => (t.statusNegative, t.onStatusNegative),
      ShehnatButtonVariant.signature => (
        t.signatureAccent,
        t.onSignatureAccent,
      ),
      _ => (t.surface, t.primary),
    };
    return Semantics(
      button: true,
      enabled: active,
      liveRegion: loading,
      child: FilledButton(
        onPressed: active ? onPressed : null,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          elevation: const WidgetStatePropertyAll(0.0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ShehnatRadius.control),
            ),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled)
                ? t.surfaceSubtle
                : variant == ShehnatButtonVariant.ghost
                ? Colors.transparent
                : variant == ShehnatButtonVariant.primary &&
                      s.contains(WidgetState.hovered)
                ? t.primaryHover
                : bg,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? t.ink : fg,
          ),
          overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.08)),
          side: WidgetStateProperty.resolveWith(
            (s) => BorderSide(
              color: s.contains(WidgetState.focused)
                  ? t.focusRing
                  : variant == ShehnatButtonVariant.secondary
                  ? t.lineStrong
                  : Colors.transparent,
              width: s.contains(WidgetState.focused) ? 2 : 1,
            ),
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            if (loading)
              SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: t.ink),
              )
            else if (illustration != null)
              ShehnatIllustration(
                illustration!,
                size: 32,
                enabled: active,
                onDark:
                    active &&
                    bg.computeLuminance() < 0.20 &&
                    variant != ShehnatButtonVariant.ghost,
              ),
            ShehnatFitText(
              loading ? '$label — loading' : label,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

enum ShehnatStatus {
  draft('Draft'),
  pending('Pending'),
  inReview('In Review'),
  approved('Approved'),
  funded('Funded'),
  inTransit('In Transit'),
  completed('Completed'),
  settled('Settled'),
  failed('Failed'),
  cancelled('Cancelled');

  const ShehnatStatus(this.label);
  final String label;
}

class ShehnatStatusChip extends StatelessWidget {
  const ShehnatStatusChip({super.key, required this.status});
  final ShehnatStatus status;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final (color, icon) = switch (status) {
      ShehnatStatus.pending ||
      ShehnatStatus.inReview => (t.statusAttention, Icons.schedule_outlined),
      ShehnatStatus.approved ||
      ShehnatStatus.funded ||
      ShehnatStatus.completed ||
      ShehnatStatus.settled => (t.statusPositive, Icons.check_outlined),
      ShehnatStatus.failed => (t.statusNegative, Icons.close_outlined),
      ShehnatStatus.inTransit => (t.primary, Icons.arrow_forward_outlined),
      ShehnatStatus.cancelled => (t.lineStrong, Icons.close_outlined),
      _ => (t.lineStrong, Icons.remove_outlined),
    };
    return Semantics(
      label: 'Status: ${status.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(ShehnatRadius.control),
          border: Border.all(color: color),
        ),
        child: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 16, color: color),
            Text(
              status.label,
              style: Theme.of(c).textTheme.bodySmall?.copyWith(color: t.ink),
            ),
          ],
        ),
      ),
    );
  }
}

class ShehnatKpiCard extends StatelessWidget {
  const ShehnatKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.currency,
    this.asOf,
    this.source,
    this.signature = false,
    this.illustration,
  });
  final String label, value, currency;
  final String? asOf, source;
  final bool signature;
  final ShehnatArt? illustration;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: signature ? t.signatureBg : t.surface,
          border: Border.all(color: signature ? t.signatureBg : t.line),
          borderRadius: BorderRadius.circular(
            signature ? ShehnatRadius.panel : ShehnatRadius.card,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(c).textTheme.bodySmall?.copyWith(
                      color: signature ? t.signatureAccent : t.ink,
                    ),
                  ),
                ),
                if (illustration != null && MediaQuery.sizeOf(c).width >= 360)
                  ShehnatIllustration(
                    illustration!,
                    size: 56,
                    onDark:
                        signature && t.signatureBg.computeLuminance() < 0.20,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: ShehnatSpace.space1,
              textDirection: TextDirection.ltr,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _displayMoney(currency, value),
                  textDirection: TextDirection.ltr,
                  style: Theme.of(c).textTheme.displaySmall?.copyWith(
                    fontFamily: 'Inter',
                    package: 'shehnat_ui',
                    fontSize: 36,
                    height: 44 / 36,
                    color: signature ? t.signatureInk : t.ink,
                    fontFeatures: _numbers,
                  ),
                ),
              ],
            ),
            if (asOf != null) const SizedBox(height: 8),
            if (asOf != null)
              Text(
                'As of $asOf',
                style: Theme.of(c).textTheme.bodySmall?.copyWith(
                  color: signature ? t.signatureMuted : t.inkMuted,
                ),
              ),
            if (source != null)
              Text(
                'Source: $source',
                style: Theme.of(c).textTheme.bodySmall?.copyWith(
                  color: signature ? t.signatureMuted : t.inkMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum ShehnatMoneyKind { line, deduction, net }

class ShehnatMoneyRow extends StatelessWidget {
  const ShehnatMoneyRow({
    super.key,
    required this.label,
    required this.amount,
    required this.currency,
    this.asOf,
    this.source,
    this.kind = ShehnatMoneyKind.line,
  });
  final String label, amount, currency;
  final String? asOf, source;
  final ShehnatMoneyKind kind;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final caption = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShehnatFitText(label, style: Theme.of(c).textTheme.bodyLarge),
        if (asOf != null || source != null)
          Text(
            [asOf, source].nonNulls.join(' · '),
            style: Theme.of(c).textTheme.bodySmall?.copyWith(color: t.inkMuted),
          ),
      ],
    );
    final value = Text(
      '${kind == ShehnatMoneyKind.deduction ? '− ' : ''}${_displayMoney(currency, amount)}',
      style: _numberStyle(c),
      textDirection: TextDirection.ltr,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: kind == ShehnatMoneyKind.net ? t.lineStrong : t.line,
            width: kind == ShehnatMoneyKind.net ? 2 : 1,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (c, b) =>
            b.maxWidth < 340 || MediaQuery.textScalerOf(c).scale(16) > 22
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [caption, const SizedBox(height: 8), value],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: caption),
                  const SizedBox(width: 16),
                  Flexible(child: value),
                ],
              ),
      ),
    );
  }
}

class ShehnatPanel extends StatelessWidget {
  const ShehnatPanel({
    super.key,
    this.title,
    this.eyebrow,
    required this.child,
    this.deep = false,
    this.illustration,
  });
  final ShehnatArt? illustration;
  final String? title, eyebrow;
  final Widget child;
  final bool deep;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final theme = Theme.of(c);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: deep ? t.signatureBg : t.surface,
        border: Border.all(color: deep ? t.signatureBg : t.line),
        borderRadius: BorderRadius.circular(ShehnatRadius.panel),
      ),
      child: Theme(
        data: theme.copyWith(
          textTheme: deep
              ? theme.textTheme.apply(
                  bodyColor: t.signatureInk,
                  displayColor: t.signatureInk,
                )
              : theme.textTheme,
        ),
        child: DefaultTextStyle(
          style: theme.textTheme.bodyLarge!.copyWith(
            color: deep ? t.signatureInk : t.ink,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: deep ? t.signatureAccent : t.accentText,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (title != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (illustration != null) ...[
                      ShehnatIllustration(
                        illustration!,
                        size: 44,
                        onDark: deep && t.signatureBg.computeLuminance() < 0.20,
                      ),
                      const SizedBox(width: ShehnatSpace.space1),
                    ],
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title!,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: deep ? t.signatureInk : t.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class ShehnatShipmentCard extends StatelessWidget {
  const ShehnatShipmentCard({
    super.key,
    required this.reference,
    required this.commodity,
    required this.origin,
    required this.destination,
    required this.status,
    required this.targetAmount,
    required this.currency,
    required this.asOf,
    required this.participation,
    this.onOpen,
  });
  final String reference,
      commodity,
      origin,
      destination,
      targetAmount,
      currency,
      asOf,
      participation;
  final ShehnatStatus status;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext c) => ShehnatPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          reference,
          style: Theme.of(c).textTheme.bodySmall
              ?.copyWith(color: ShehnatTokens.of(c).accentText),
        ),
        const SizedBox(height: 8),
        Text(commodity, style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 8),
        ShehnatStatusChip(status: status),
        const SizedBox(height: 16),
        Text('$origin → $destination'),
        const SizedBox(height: 16),
        Text('Target amount · $asOf', style: Theme.of(c).textTheme.bodySmall),
        Text(
          _displayMoney(currency, targetAmount),
          style: _numberStyle(c),
          textDirection: TextDirection.ltr,
        ),
        const SizedBox(height: 8),
        Text('Participation: $participation'),
        if (onOpen != null) ...[
          const SizedBox(height: 16),
          ShehnatButton(
            label: 'View shipment',
            onPressed: onOpen,
            variant: ShehnatButtonVariant.secondary,
          ),
        ],
      ],
    ),
  );
}

enum ShehnatStepState { done, current, upcoming }

@immutable
class ShehnatMilestone {
  const ShehnatMilestone({
    required this.title,
    required this.state,
    this.date,
    this.detail,
  });
  final String title;
  final ShehnatStepState state;
  final String? date, detail;
}

class ShehnatTimeline extends StatelessWidget {
  const ShehnatTimeline({super.key, required this.steps});
  final List<ShehnatMilestone> steps;
  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final s in steps)
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Semantics(
            container: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  s.state == ShehnatStepState.done
                      ? Icons.check_circle_outline
                      : s.state == ShehnatStepState.current
                      ? Icons.schedule_outlined
                      : Icons.radio_button_unchecked,
                  color: s.state == ShehnatStepState.upcoming
                      ? ShehnatTokens.of(c).lineStrong
                      : ShehnatTokens.of(c).primary,
                  size: 24,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.title, style: Theme.of(c).textTheme.titleMedium),
                      Text(
                        '${switch (s.state) {
                          ShehnatStepState.done => 'Completed',
                          ShehnatStepState.current => 'In progress',
                          ShehnatStepState.upcoming => 'Upcoming',
                        }}${s.date == null ? '' : ' · ${s.date}'}',
                        style: Theme.of(c).textTheme.bodySmall,
                      ),
                      if (s.detail != null) Text(s.detail!),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class ShehnatStepper extends StatelessWidget {
  const ShehnatStepper({super.key, required this.steps});
  final List<ShehnatMilestone> steps;
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, b) =>
        b.maxWidth < 400 || MediaQuery.textScalerOf(c).scale(16) > 20
        ? ShehnatTimeline(steps: steps)
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < steps.length; i++)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}. ${steps[i].title}',
                        style: Theme.of(c).textTheme.bodySmall,
                      ),
                      Text(switch (steps[i].state) {
                        ShehnatStepState.done => 'Completed',
                        ShehnatStepState.current => 'In progress',
                        ShehnatStepState.upcoming => 'Upcoming',
                      }),
                    ],
                  ),
                ),
            ],
          ),
  );
}

enum ShehnatCalloutTone { info, attention, error, success }

class ShehnatCallout extends StatelessWidget {
  const ShehnatCallout({
    super.key,
    this.lead,
    required this.message,
    this.tone = ShehnatCalloutTone.info,
  });
  final String? lead;
  final String message;
  final ShehnatCalloutTone tone;
  @override
  Widget build(BuildContext c) {
    final t = ShehnatTokens.of(c);
    final (color, icon) = switch (tone) {
      ShehnatCalloutTone.info => (t.primary, Icons.info_outline),
      ShehnatCalloutTone.attention => (
        t.statusAttention,
        Icons.warning_amber_outlined,
      ),
      ShehnatCalloutTone.error => (t.statusNegative, Icons.error_outline),
      ShehnatCalloutTone.success => (
        t.statusPositive,
        Icons.check_circle_outline,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(ShehnatSpace.space2),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(ShehnatRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lead != null)
                  Text(
                    lead!,
                    style: Theme.of(c).textTheme.labelLarge
                        ?.copyWith(color: t.ink),
                  ),
                Text(
                  message,
                  style: Theme.of(c).textTheme.bodyMedium
                      ?.copyWith(color: t.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ShehnatEmptyState extends StatelessWidget {
  const ShehnatEmptyState({
    super.key,
    required this.title,
    this.body,
    this.action,
    this.illustration = ShehnatArt.container,
  });
  final String title;
  final String? body;
  final Widget? action;
  final ShehnatArt? illustration;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (illustration == null)
          Icon(
            Icons.inbox_outlined,
            size: 32,
            color: ShehnatTokens.of(c).primary,
          )
        else
          ShehnatIllustration(illustration!, size: 72),
        const SizedBox(height: 16),
        Text(
          title,
          style: Theme.of(c).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (body != null) ...[
          const SizedBox(height: 8),
          Text(body!, textAlign: TextAlign.center),
        ],
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

class ShehnatTextField extends StatelessWidget {
  const ShehnatTextField({
    super.key,
    required this.label,
    this.controller,
    this.helperText,
    this.validator,
    this.enabled = true,
    this.keyboardType,
    this.onChanged,
    this.readOnly = false,
    this.obscureText = false,
    this.suffixIcon,
  });
  final String label;
  final String? helperText;
  final TextEditingController? controller;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final bool readOnly, obscureText;

  /// Caller-controlled affordance with an accessible action label.
  final Widget? suffixIcon;
  @override
  Widget build(BuildContext c) => TextFormField(
    controller: controller,
    enabled: enabled,
    readOnly: readOnly,
    obscureText: obscureText,
    validator: validator,
    keyboardType: keyboardType,
    onChanged: onChanged,
    style: Theme.of(c).textTheme.bodyLarge,
    decoration: InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      suffixIcon: suffixIcon,
      helperText: helperText,
      helperMaxLines: 4,
      errorMaxLines: 4,
    ),
  );
}

class ShehnatDocHeader extends StatelessWidget {
  const ShehnatDocHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.meta,
    this.running = false,
  });
  final String title;
  final String? eyebrow, subtitle, meta;
  final bool running;
  @override
  Widget build(BuildContext c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (eyebrow != null)
        Text(
          eyebrow!,
          style: Theme.of(c).textTheme.labelSmall
              ?.copyWith(color: ShehnatTokens.of(c).accentText),
        ),
      Text(
        title,
        style: running
            ? Theme.of(c).textTheme.titleMedium
            : Theme.of(c).textTheme.headlineSmall,
      ),
      if (subtitle != null) Text(subtitle!),
      if (meta != null) Text(meta!, style: Theme.of(c).textTheme.bodySmall),
    ],
  );
}

class ShehnatDataTable extends StatelessWidget {
  const ShehnatDataTable({
    super.key,
    required this.caption,
    required this.columns,
    required this.rows,
  });
  final String caption;
  final List<DataColumn> columns;
  final List<DataRow> rows;
  @override
  Widget build(BuildContext c) => Semantics(
    label: caption,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStatePropertyAll(
          ShehnatTokens.of(c).surfaceSubtle,
        ),
        dataRowMinHeight: 56,
        dataRowMaxHeight: 120,
        columns: columns,
        rows: rows,
      ),
    ),
  );
}

class ShehnatSignatureBlock extends StatelessWidget {
  const ShehnatSignatureBlock({
    super.key,
    required this.parties,
    this.fields = const ['Name', 'Title', 'Signature', 'Date'],
  });
  final List<String> parties, fields;
  @override
  Widget build(BuildContext c) => Wrap(
    spacing: 24,
    runSpacing: 24,
    children: [
      for (final party in parties)
        SizedBox(
          width: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(party, style: Theme.of(c).textTheme.titleMedium),
              for (final field in fields)
                Padding(
                  padding: const EdgeInsets.only(top: 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Divider(color: ShehnatTokens.of(c).lineStrong),
                      Text(field, style: Theme.of(c).textTheme.bodySmall),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

/// Uses the unchanged full lockup. No symbol-only asset was provided.
class ShehnatLogo extends StatelessWidget {
  const ShehnatLogo({super.key, this.width = 160}) : assert(width >= 160);
  final double width;
  @override
  Widget build(BuildContext c) => Container(
    color: Colors.white,
    padding: const EdgeInsets.all(16),
    child: Image.asset(
      'assets/images/logo.png',
      package: 'shehnat_ui',
      width: width,
      height: width,
      fit: BoxFit.contain,
      semanticLabel: 'Shehnat Halal Investments',
    ),
  );
}

/// Section heading announced as a heading by screen readers.
class ShehnatHeading extends StatelessWidget {
  const ShehnatHeading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// One review-and-confirm dialog for every financial command.
///
/// The safe action (cancel) takes initial keyboard focus so Enter never
/// confirms by accident, the title is announced as a heading and the dialog
/// scrolls under large text. Returns true only on explicit confirmation.
Future<bool> showShehnatConfirmation(
  BuildContext context, {
  required String title,
  required String summary,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  ShehnatArt? illustration,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Semantics(header: true, child: Text(title)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (illustration != null) ...[
            Center(child: ShehnatIllustration(illustration, size: 64)),
            const SizedBox(height: ShehnatSpace.space1),
          ],
          Text(summary),
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(dialog).colorScheme.error,
                  foregroundColor: Theme.of(dialog).colorScheme.onError,
                )
              : null,
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Visual-only funding progress. The host supplies the authoritative percentage
/// in basis points (6400 = 64%). Missing or invalid data is never shown as zero.
class ShehnatFundingProgress extends StatelessWidget {
  const ShehnatFundingProgress({
    super.key,
    required this.basisPoints,
    required this.label,
    required this.unavailableLabel,
  });

  final int? basisPoints;
  final String label, unavailableLabel;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final points = basisPoints;
    if (points == null || points < 0 || points > 10000) {
      return ShehnatCallout(
        lead: label,
        message: unavailableLabel,
        tone: ShehnatCalloutTone.attention,
      );
    }
    final whole = points ~/ 100;
    final remainder = points % 100;
    final percent = remainder == 0
        ? '$whole%'
        : '$whole.${remainder.toString().padLeft(2, '0')}%';
    return Semantics(
      label: '$label: $percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: ShehnatSpace.space1,
            children: [
              Text(label),
              Text(
                percent,
                style: _numberStyle(context),
                textDirection: TextDirection.ltr,
              ),
            ],
          ),
          const SizedBox(height: ShehnatSpace.space1),
          LinearProgressIndicator(
            value: points / 10000,
            minHeight: 8,
            color: t.primary,
            backgroundColor: t.surfaceSubtle,
            borderRadius: BorderRadius.circular(ShehnatRadius.control),
          ),
        ],
      ),
    );
  }
}

/// A visual shortcut; a null callback stays disabled. Eligibility and commands
/// remain entirely with the host application.
class ShehnatQuickAction extends StatelessWidget {
  const ShehnatQuickAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.illustration,
  });

  final String label;
  final IconData icon;
  final ShehnatArt? illustration;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.all(ShehnatSpace.space2),
        foregroundColor: t.primary,
        side: BorderSide(color: t.lineStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.control),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (illustration == null)
            Icon(icon, size: 24)
          else
            ShehnatIllustration(
              illustration!,
              size: 48,
              enabled: onPressed != null,
            ),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatFitText(label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
