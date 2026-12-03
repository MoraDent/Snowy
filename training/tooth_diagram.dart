import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Schematic frontal silhouettes. Upper teeth point down toward the bite;
/// lower teeth point up. Paths are drawn in a 40 × 64 coordinate system.
class ToothSilhouette extends CustomPainter {
  ToothSilhouette(this.position, this.upper, this.fill, this.outline);
  final int position;
  final bool upper;
  final Color fill, outline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 64);
    if (upper) {
      canvas.translate(0, 64);
      canvas.scale(1, -1);
    }
    final path = Path();
    if (position >= 6) {
      path.moveTo(4, 12);
      path.cubicTo(4, 4, 11, 5, 14, 6);
      path.quadraticBezierTo(20, 2, 25, 6);
      path.cubicTo(37, 3, 40, 13, 34, 29);
      path.cubicTo(35, 42, 36, 59, 31, 59);
      path.quadraticBezierTo(27, 59, 23, 38);
      path.quadraticBezierTo(21, 33, 18, 39);
      path.cubicTo(14, 47, 13, 61, 8, 59);
      path.quadraticBezierTo(4, 56, 7, 29);
      path.quadraticBezierTo(2, 21, 4, 12);
    } else if (position >= 4) {
      path.moveTo(8, 26);
      path.cubicTo(1, 12, 8, 2, 17, 7);
      path.quadraticBezierTo(21, 10, 25, 6);
      path.cubicTo(35, 3, 38, 15, 31, 27);
      path.cubicTo(28, 38, 25, 59, 20, 59);
      path.quadraticBezierTo(15, 59, 8, 26);
    } else {
      path.moveTo(11, 27);
      if (position == 3) {
        path.quadraticBezierTo(5, 15, 14, 10);
        path.quadraticBezierTo(18, 7, 20, 4);
        path.quadraticBezierTo(23, 8, 27, 11);
        path.quadraticBezierTo(35, 15, 28, 27);
      } else {
        path.cubicTo(8, 19, 6, 6, 11, 6);
        path.quadraticBezierTo(20, 8, 29, 6);
        path.cubicTo(34, 6, 32, 18, 28, 27);
      }
      path.cubicTo(27, 42, 24, 60, 20, 60);
      path.cubicTo(15, 60, 13, 39, 11, 27);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ToothSilhouette oldDelegate) =>
      position != oldDelegate.position ||
      upper != oldDelegate.upper ||
      fill != oldDelegate.fill ||
      outline != oldDelegate.outline;
}

/// The crown inset uses shared draw and hit-test geometry so clicking a
/// displayed surface selects that exact FDI surface.
class CrownDiagram extends CustomPainter {
  CrownDiagram(
    this.surfaces,
    this.conditions,
    this.selected,
    this.colors,
    this.anterior,
  );
  final List<String> surfaces;
  final Map<String, Color> conditions;
  final String selected;
  final ColorScheme colors;
  final bool anterior;

  static const _corners = [
    Offset(5, 5),
    Offset(95, 5),
    Offset(95, 95),
    Offset(5, 95),
  ];

  List<Path> get regions {
    final top = anterior ? 43.0 : 31.0;
    final bottom = anterior ? 57.0 : 69.0;
    final center = [
      Offset(31, top),
      Offset(69, top),
      Offset(69, bottom),
      Offset(31, bottom),
    ];
    return [
      for (var i = 0; i < 4; i++)
        Path()..addPolygon([
          _corners[i],
          _corners[(i + 1) % 4],
          center[(i + 1) % 4],
          center[i],
        ], true),
      Path()..addPolygon(center, true),
    ];
  }

  RRect get outline =>
      RRect.fromLTRBR(5, 5, 95, 95, Radius.circular(anterior ? 13 : 26));

  String? hit(Offset point, Size size) {
    final normalized = Offset(
      point.dx * 100 / size.width,
      point.dy * 100 / size.height,
    );
    if (!outline.contains(normalized)) return null;
    final paths = regions;
    for (var i = 0; i < paths.length; i++) {
      if (paths[i].contains(normalized)) return surfaces[i];
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    canvas.clipRRect(outline);
    final paths = regions;
    for (var i = 0; i < paths.length; i++) {
      final code = surfaces[i];
      canvas.drawPath(
        paths[i],
        Paint()
          ..color =
              conditions[code] ??
              conditions['whole'] ??
              colors.surfaceContainerHigh,
      );
      canvas.drawPath(
        paths[i],
        Paint()
          ..color = colors.outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
      if (code == selected || selected == 'whole') {
        canvas.drawPath(
          paths[i],
          Paint()
            ..color = colors.onSurface
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CrownDiagram oldDelegate) =>
      !listEquals(surfaces, oldDelegate.surfaces) ||
      !mapEquals(conditions, oldDelegate.conditions) ||
      selected != oldDelegate.selected ||
      colors != oldDelegate.colors ||
      anterior != oldDelegate.anterior;
}
