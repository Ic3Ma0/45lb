import 'dart:io';

import 'figure_picker.dart';
import 'local_directory.dart';

class FigureStore {
  const FigureStore({this.directory});
  final Directory? directory;

  Future<File> _file() async =>
      File('${(directory ?? await localDirectory()).path}/demo-figure.txt');

  Future<DemoFigure?> read() async {
    final file = await _file();
    try {
      final value = (await file.readAsString()).trim();
      return DemoFigure.values
          .where((figure) => figure.name == value)
          .firstOrNull;
    } on PathNotFoundException {
      return null;
    }
  }

  Future<void> save(DemoFigure figure) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(figure.name, flush: true);
    await temp.rename(file.path);
  }
}
