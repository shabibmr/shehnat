part of '../components.dart';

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
