part of '../components.dart';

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
    final value = ShehnatFitText(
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
