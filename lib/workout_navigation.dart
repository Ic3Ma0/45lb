import 'package:material_ui/material_ui.dart';

import 'training_effects.dart';

class WorkoutNavigation extends StatelessWidget {
  const WorkoutNavigation({
    super.key,
    required this.index,
    required this.onSelect,
  });
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 3, 12, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xff514838)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: NavigationBar(
              height: 57,
              animationDuration: effectDuration(context, 300),
              selectedIndex: index,
              onDestinationSelected: onSelect,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.fitness_center),
                  selectedIcon: Icon(
                    Icons.fitness_center,
                    color: brassHighlight,
                    shadows: [Shadow(color: brass, blurRadius: 8)],
                  ),
                  label: 'Floor',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(
                    Icons.calendar_month_outlined,
                    color: brassHighlight,
                    shadows: [Shadow(color: brass, blurRadius: 8)],
                  ),
                  label: 'Week',
                ),
                NavigationDestination(
                  icon: Icon(Icons.show_chart),
                  selectedIcon: Icon(
                    Icons.show_chart,
                    color: brassHighlight,
                    shadows: [Shadow(color: brass, blurRadius: 8)],
                  ),
                  label: 'Progress',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune),
                  selectedIcon: Icon(
                    Icons.tune,
                    color: brassHighlight,
                    shadows: [Shadow(color: brass, blurRadius: 8)],
                  ),
                  label: 'My gym',
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
