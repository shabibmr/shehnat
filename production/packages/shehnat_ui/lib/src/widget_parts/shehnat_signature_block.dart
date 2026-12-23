part of '../components.dart';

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
