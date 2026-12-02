import 'package:forty_five_lb/figure_picker.dart';
import 'package:forty_five_lb/figure_store.dart';

class MemoryFigureStore extends FigureStore {
  MemoryFigureStore([this.figure]);
  DemoFigure? figure;
  bool failWrites = false;

  @override
  Future<DemoFigure?> read() async => figure;

  @override
  Future<void> save(DemoFigure figure) async {
    if (failWrites) throw StateError('write failed');
    this.figure = figure;
  }
}
