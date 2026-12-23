part of '../components.dart';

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
