import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Logo do YouFarm desenhada em código (sem arquivo de imagem): paisagem com
/// sol, colinas e um broto, dentro de um selo circular. Escala sem perder nitidez.
///
/// Para usar a logo oficial em PNG/SVG, troque o conteúdo de [build] por
/// `Image.asset(...)`; todas as telas que usam este widget acompanham.
class YouFarmLogo extends StatelessWidget {
  const YouFarmLogo({super.key, this.size = 120, this.withShadow = true});

  final double size;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo do YouFarm',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.card,
          border: Border.all(color: AppColors.card, width: size * 0.035),
          boxShadow: withShadow
              ? const [
                  BoxShadow(color: AppColors.shadow, blurRadius: 14, offset: Offset(0, 6)),
                ]
              : null,
        ),
        child: ClipOval(
          child: CustomPaint(size: Size.square(size), painter: _LogoPainter()),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Céu
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFE3F5EC),
    );

    // Sol
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.28),
      w * 0.11,
      Paint()..color = AppColors.warning,
    );

    // Colina de trás
    final farHill = Path()
      ..moveTo(0, h * 0.68)
      ..quadraticBezierTo(w * 0.30, h * 0.50, w * 0.62, h * 0.66)
      ..quadraticBezierTo(w * 0.82, h * 0.75, w, h * 0.62)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(farHill, Paint()..color = AppColors.primary);

    // Colina da frente
    final nearHill = Path()
      ..moveTo(0, h * 0.80)
      ..quadraticBezierTo(w * 0.35, h * 0.62, w * 0.70, h * 0.78)
      ..quadraticBezierTo(w * 0.88, h * 0.85, w, h * 0.76)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(nearHill, Paint()..color = AppColors.primaryDeep);

    // Broto: caule e duas folhas
    final stem = Paint()
      ..color = AppColors.card
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.03;
    canvas.drawLine(Offset(w * 0.5, h * 0.76), Offset(w * 0.5, h * 0.55), stem);

    final leaf = Paint()..color = AppColors.success;
    canvas.drawPath(_leaf(Offset(w * 0.5, h * 0.60), Offset(w * 0.33, h * 0.47), w * 0.07), leaf);
    canvas.drawPath(_leaf(Offset(w * 0.5, h * 0.56), Offset(w * 0.68, h * 0.42), w * 0.07), leaf);
  }

  /// Folha: curva de [base] até [tip], com largura máxima de ~2 × [width].
  Path _leaf(Offset base, Offset tip, double width) {
    final mid = Offset.lerp(base, tip, 0.5)!;
    final dir = tip - base;
    final normal = Offset(-dir.dy, dir.dx) / dir.distance;
    final c1 = mid + normal * width;
    final c2 = mid - normal * width;
    return Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(c1.dx, c1.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(c2.dx, c2.dy, base.dx, base.dy)
      ..close();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
