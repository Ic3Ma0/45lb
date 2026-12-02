import 'package:material_ui/material_ui.dart';

import 'figure_picker.dart';
import 'figure_store.dart';
import 'navigation_home.dart';
import 'training_log.dart';
import 'gym_equipment.dart';

void main() => runApp(const TrainingApp());

class TrainingApp extends StatefulWidget {
  const TrainingApp({
    super.key,
    this.log = const TrainingLog(),
    this.figureStore = const FigureStore(),
    this.gymStore = const GymStore(),
  });
  final TrainingLog log;
  final FigureStore figureStore;
  final GymStore gymStore;

  @override
  State<TrainingApp> createState() => _TrainingAppState();
}

class _TrainingAppState extends State<TrainingApp> {
  DemoFigure? _figure;
  bool _loading = true;
  bool _readFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final figure = await widget.figureStore.read();
      if (!mounted) return;
      setState(() {
        _figure = figure;
        _loading = false;
        _readFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _readFailed = true;
      });
    }
  }

  Future<void> _save(DemoFigure figure) async {
    await widget.figureStore.save(figure);
    if (mounted) setState(() => _figure = figure);
  }

  Widget _home() {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_readFailed) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () {
              setState(() => _loading = true);
              _load();
            },
            child: const Text('形象读取失败，点此重试'),
          ),
        ),
      );
    }
    return NavigationHome(
      figure: _figure ?? DemoFigure.male,
      onSaveFigure: _save,
      log: widget.log,
      gymStore: widget.gymStore,
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: '45 LB',
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: const Color(0xFFE9BC65),
            brightness: Brightness.dark,
          ).copyWith(
            primary: const Color(0xFFD8B776),
            surface: const Color(0xff191919),
            surfaceContainer: const Color(0xff202020),
            surfaceContainerHigh: const Color(0xff272727),
            surfaceContainerLow: const Color(0xff202020),
            secondaryContainer: const Color(0xff514735),
          ),
      cardTheme: const CardThemeData(color: Color(0xff212121), elevation: 0),
      navigationBarTheme: const NavigationBarThemeData(
        height: 65,
        backgroundColor: Color(0xff1e1e1e),
        indicatorColor: Color(0xff473e30),
      ),
      scaffoldBackgroundColor: const Color(0xFF171717),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF1B1C1E),
        border: OutlineInputBorder(),
      ),
    ),
    home: _home(),
  );
}
