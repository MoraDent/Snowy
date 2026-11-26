import 'package:flutter/material.dart';

import 'theme.dart';

/// Standard-painted surfaces from the approved Desktop Weekly V2 reference.
abstract final class SnowyDesktop {
  static const railWidth = 181.0;
  static const canvas = Color(0xff131b1e);
  static const header = Color(0xff171e22);
  static const grid = Color(0xff11191c);
  static const line = Color(0xff303a3d);
  static const field = Color(0xff252e32);
  static const muted = Color(0xffb9c2c1);
  static const mint = Color(0xff63efd0);

  static const chrome = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [header, Color(0xff0f171a), Color(0xff0c1316)],
  );
  static const workspace = RadialGradient(
    center: Alignment(-.60, -.82),
    radius: 1.25,
    colors: [Color(0xff192326), canvas, Color(0xff10171a)],
    stops: [0, .55, 1],
  );
  static const rail = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xff182428), Color(0xff091114), Color(0xff0c1d20)],
  );
  static const selection = LinearGradient(
    colors: [Color(0xff205745), Color(0xff153532), Color(0xff132c2b)],
    stops: [0, .5, 1],
  );
  static const day = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xff098063), Color(0xff076a50), Color(0xff0a5545)],
    stops: [0, .35, 1],
  );
  static const action = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xff43e3ad), Color(0xff1ab382)],
  );
  static const fieldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xff252e32), Color(0xff1d2529)],
  );

  static Color appointmentAccent(String status) => switch (status) {
    'booked' => mint,
    'arrived' => const Color(0xff8cc7ff),
    'cancelled' => const Color(0xffd4b8ed),
    _ => muted,
  };

  static ThemeData theme(Brightness brightness, {bool arabic = false}) {
    final base = buildSnowyTheme(brightness: brightness);
    final dark = brightness == Brightness.dark;
    final colors = dark
        ? base.colorScheme.copyWith(
            primary: mint,
            onPrimary: const Color(0xff08281f),
            surface: canvas,
            onSurface: const Color(0xfff3f7f6),
            onSurfaceVariant: muted,
            surfaceContainer: header,
            surfaceContainerHigh: field,
            outlineVariant: line,
          )
        : base.colorScheme;
    TextTheme useDesktopFonts(TextTheme text) => text.apply(
      fontFamily: arabic ? 'Tahoma' : 'Segoe UI',
      fontFamilyFallback: const ['Tahoma', 'Arial', 'Roboto'],
    );

    return base.copyWith(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      textTheme: useDesktopFonts(base.textTheme),
      primaryTextTheme: useDesktopFonts(base.primaryTextTheme),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: dark ? header : colors.surface,
        foregroundColor: colors.onSurface,
      ),
    );
  }
}

class SnowyDesktopAction extends StatelessWidget {
  const SnowyDesktopAction({
    required this.label,
    required this.onPressed,
    this.compact = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: enabled ? SnowyDesktop.action : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: const Color(0xff08281f),
          minimumSize: Size(0, compact ? 34 : SnowyUi.controlHeight),
          visualDensity: compact ? VisualDensity.standard : null,
          textStyle: compact ? Theme.of(context).textTheme.labelMedium : null,
          padding: compact ? const EdgeInsets.symmetric(horizontal: 11) : null,
          tapTargetSize: compact ? MaterialTapTargetSize.shrinkWrap : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onPressed,
        icon: const SnowyOutlineIcon(SnowyGlyph.plus, size: 19),
        label: Text(label),
      ),
    );
  }
}

enum SnowyGlyph { calendar, tooth, building, search, left, right, plus, pin }

class SnowyOutlineIcon extends StatelessWidget {
  const SnowyOutlineIcon(this.glyph, {super.key, this.size = 16, this.color});

  final SnowyGlyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _OutlinePainter(
        glyph,
        color ??
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.glyph, this.color);
  final SnowyGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final ink = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x1, double y1, double x2, double y2) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), ink);
    void circle(double x, double y, double radius) =>
        canvas.drawCircle(Offset(x, y), radius, ink);
    void box(double x, double y, double w, double h, double radius) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(radius),
          ),
          ink,
        );

    final path = Path();
    switch (glyph) {
      case SnowyGlyph.calendar:
        box(3, 5, 18, 16, 3);
        line(3, 10, 21, 10);
        line(8, 3, 8, 7);
        line(16, 3, 16, 7);
      case SnowyGlyph.tooth:
        path.moveTo(12, 6);
        path.cubicTo(10, 6, 8.5, 3, 5.5, 4);
        path.cubicTo(1, 5, 3, 12.5, 5.5, 18.5);
        path.cubicTo(7.5, 22, 9, 19, 10, 16);
        path.quadraticBezierTo(12, 12.7, 14, 16);
        path.cubicTo(15, 19, 16.5, 22, 18.5, 18.5);
        path.cubicTo(21, 12.5, 23, 5, 18.5, 4);
        path.cubicTo(15.5, 3, 14, 6, 12, 6);
        path.close();
      case SnowyGlyph.building:
        box(3, 5, 13, 16, 2);
        box(7, 16, 5, 5, .5);
        path.moveTo(16, 9);
        path.lineTo(21, 9);
        path.lineTo(21, 21);
        for (final y in [9.0, 12.5]) {
          line(7, y, 8, y);
          line(11, y, 12, y);
        }
      case SnowyGlyph.search:
        circle(10, 10, 6.5);
        line(15, 15, 21, 21);
      case SnowyGlyph.left:
        line(15, 5, 8, 12);
        line(8, 12, 15, 19);
      case SnowyGlyph.right:
        line(9, 5, 16, 12);
        line(16, 12, 9, 19);
      case SnowyGlyph.plus:
        line(5, 12, 19, 12);
        line(12, 5, 12, 19);
      case SnowyGlyph.pin:
        circle(12, 10, 2.6);
        path.moveTo(12, 22);
        path.cubicTo(7.5, 18, 4.5, 14.5, 4.5, 10);
        path.cubicTo(4.5, .3, 19.5, .3, 19.5, 10);
        path.cubicTo(19.5, 14.5, 16.5, 18, 12, 22);
        path.close();
    }
    canvas.drawPath(path, ink);
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) =>
      glyph != oldDelegate.glyph || color != oldDelegate.color;
}

class SnowyMark extends CustomPainter {
  const SnowyMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 53, size.height / 45);
    // Geometry from the project's separately preserved mark trace.
    final mark = Path()
      ..moveTo(26.5, 9.7)
      ..cubicTo(23.7, 9.7, 20.6, 5.2, 15.2, 5.2)
      ..cubicTo(8.8, 5.2, 5.7, 10.4, 5.7, 16.2)
      ..cubicTo(5.7, 23.4, 9.6, 32.3, 13.9, 37.8)
      ..cubicTo(16.3, 40.9, 18.9, 40.3, 21, 37.1)
      ..cubicTo(23.1, 33.9, 23.7, 28.7, 26.8, 28.7)
      ..cubicTo(30.1, 28.7, 30.8, 34, 32.9, 37.2)
      ..cubicTo(35, 40.5, 37.7, 40.8, 40, 37.7)
      ..cubicTo(44.2, 32.1, 47.4, 23.2, 47.4, 16.3)
      ..cubicTo(47.4, 10.2, 44.1, 5.2, 37.9, 5.2)
      ..cubicTo(32.1, 5.2, 29.3, 9.7, 26.5, 9.7)
      ..close();
    canvas.drawPath(
      mark,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xffa8f9e4),
            Color(0xff49e3bd),
            Color(0xff16b486),
            Color(0xff0e674f),
          ],
          stops: [0, .43, .74, 1],
        ).createShader(const Rect.fromLTWH(8, 5, 39, 35)),
    );
  }

  @override
  bool shouldRepaint(SnowyMark oldDelegate) => false;
}

class SnowyRailAccent extends CustomPainter {
  const SnowyRailAccent();

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.save();
    canvas.clipRect(area);
    canvas.scale(size.width / 181, size.height / 84);
    canvas.drawRect(
      area,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(.35, -.25),
          radius: .67,
          colors: [Color(0x55216c71), Color(0x00183138)],
        ).createShader(const Rect.fromLTWH(0, 0, 181, 84)),
    );

    final crest = Path()
      ..moveTo(0, 43)
      ..cubicTo(37, 39, 60, 14, 104, 7)
      ..cubicTo(132, 1, 156, 8, 181, 18);
    final base = Path.from(crest)
      ..lineTo(181, 84)
      ..lineTo(0, 84)
      ..close();
    canvas.drawPath(
      base,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff1d4b50), Color(0xff0c2024), Color(0xff0c171b)],
          stops: [0, .50, 1],
        ).createShader(const Rect.fromLTWH(0, 0, 181, 84)),
    );
    canvas.drawPath(
      crest,
      Paint()
        ..color = const Color(0xff37737c)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9,
    );

    final fold = Path()
      ..moveTo(0, 43)
      ..cubicTo(37, 39, 60, 14, 104, 7)
      ..cubicTo(75, 22, 76, 44, 59, 63)
      ..cubicTo(53, 71, 45, 80, 28, 84)
      ..lineTo(0, 84)
      ..close();
    canvas.drawPath(
      fold,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0x1470d6dc), Color(0x9c32858b), Color(0x67234950)],
          stops: [0, .61, 1],
        ).createShader(const Rect.fromLTWH(0, 0, 181, 84)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SnowyRailAccent oldDelegate) => false;
}
