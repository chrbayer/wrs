import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// A text for scanning with the camera of another device.
class QrView extends StatelessWidget {
  const QrView(this.text, {super.key, this.size = 200});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _QrPainter(
        QrImage(
          QrCode(
            payload: QrPayload.fromString(text),
            errorCorrectLevel: QrErrorCorrectLevel.medium,
          ),
        ),
      ),
    ),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.image);
  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    // Dark on light in both themes, with the margin scanners expect.
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final n = image.moduleCount;
    final cell = size.width / (n + 8);
    final path = Path();
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (image.isDark(y, x)) {
          path.addRect(
            Rect.fromLTWH((x + 4) * cell, (y + 4) * cell, cell, cell),
          );
        }
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}
