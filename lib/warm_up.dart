import 'dart:async';

import 'package:material_ui/material_ui.dart';

class WarmUp extends StatefulWidget {
  const WarmUp({super.key, required this.items});
  final Set<String> items;
  @override
  State<WarmUp> createState() => _WarmUpState();
}

class _WarmUpState extends State<WarmUp> {
  late String choice = widget.items.first;
  int minutes = 5;
  DateTime? until;
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void start() {
    setState(() => until = DateTime.now().add(Duration(minutes: minutes)));
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
      if (!until!.isAfter(DateTime.now())) timer?.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final remaining = until
        ?.difference(DateTime.now())
        .inSeconds
        .clamp(0, 3600);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('训练前热身', style: Theme.of(context).textTheme.headlineSmall),
            if (remaining == null) ...[
              Wrap(
                spacing: 5,
                children: [
                  for (final c in widget.items)
                    ChoiceChip(
                      label: Text(c),
                      selected: choice == c,
                      onSelected: (_) => setState(() => choice = c),
                    ),
                ],
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in [3, 5, 8, 10])
                    ChoiceChip(
                      label: Text('$n 分钟'),
                      selected: n == minutes,
                      onSelected: (_) => setState(() => minutes = n),
                    ),
                ],
              ),
              FilledButton(onPressed: start, child: const Text('开始热身')),
            ] else ...[
              Text(
                '$choice · ${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
                style: Theme.of(context).textTheme.displaySmall,
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('结束热身'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
