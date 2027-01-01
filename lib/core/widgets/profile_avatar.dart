import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';

class ProfileAvatarSpec {
  final int id;
  final String label;
  final Color accent;
  final IconData? icon;
  final bool isCatMascot;

  const ProfileAvatarSpec({
    required this.id,
    required this.label,
    required this.accent,
    this.icon,
    this.isCatMascot = false,
  });
}

/// Single canonical profile avatar model & renderer shared between
/// [EditProfileSheet] and [SettingsScreen] (R03.2.6).
///
/// Variant `0` preserves the classic EloRack cat mascot for backwards
/// compatibility with existing `avatarVariant: 0` persisted settings.
class ProfileAvatarCatalog {
  ProfileAvatarCatalog._();

  static const List<ProfileAvatarSpec> specs = [
    ProfileAvatarSpec(
      id: 0,
      label: 'Workbench Cat',
      accent: ObsidianColors.sand,
      isCatMascot: true,
    ),
    ProfileAvatarSpec(
      id: 1,
      label: 'Microcontroller',
      accent: ObsidianColors.sage,
      icon: Icons.memory_rounded,
    ),
    ProfileAvatarSpec(
      id: 2,
      label: 'Maker Tools',
      accent: ObsidianColors.sand,
      icon: Icons.handyman_rounded,
    ),
    ProfileAvatarSpec(
      id: 3,
      label: 'High Voltage',
      accent: ObsidianColors.amber,
      icon: Icons.bolt_rounded,
    ),
    ProfileAvatarSpec(
      id: 4,
      label: 'Launch Lab',
      accent: ObsidianColors.coral,
      icon: Icons.rocket_launch_rounded,
    ),
    ProfileAvatarSpec(
      id: 5,
      label: 'RF & Sensors',
      accent: Color(0xFF9EB5B8),
      icon: Icons.sensors_rounded,
    ),
    ProfileAvatarSpec(
      id: 6,
      label: 'Dev Board',
      accent: Color(0xFFC2B2C9),
      icon: Icons.developer_board_rounded,
    ),
  ];

  static ProfileAvatarSpec resolve(int variant) {
    final safe = variant.clamp(0, specs.length - 1);
    return specs[safe];
  }
}

class ProfileAvatarWidget extends StatelessWidget {
  final int variant;
  final double size;
  final double borderRadius;
  final bool selected;

  const ProfileAvatarWidget({
    super.key,
    required this.variant,
    this.size = 64,
    this.borderRadius = 18,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final spec = ProfileAvatarCatalog.resolve(variant);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected
            ? spec.accent.withValues(alpha: 0.22)
            : const Color(0xFF332923),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: selected
              ? spec.accent
              : spec.accent.withValues(alpha: 0.32),
          width: selected ? 2.0 : 1.1,
        ),
      ),
      child: Center(
        child: spec.isCatMascot
            ? _CatAvatarPainterWidget(size: size * 0.64, color: spec.accent)
            : Icon(spec.icon, size: size * 0.48, color: spec.accent),
      ),
    );
  }
}

class _CatAvatarPainterWidget extends StatelessWidget {
  final double size;
  final Color color;

  const _CatAvatarPainterWidget({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _CatAvatarPainter(color: color),
    );
  }
}

class _CatAvatarPainter extends CustomPainter {
  final Color color;

  const _CatAvatarPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.068
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.20, h * 0.46)
      ..lineTo(w * 0.20, h * 0.16)
      ..lineTo(w * 0.38, h * 0.32)
      ..quadraticBezierTo(w * 0.50, h * 0.28, w * 0.62, h * 0.32)
      ..lineTo(w * 0.80, h * 0.16)
      ..lineTo(w * 0.80, h * 0.46)
      ..quadraticBezierTo(w * 0.84, h * 0.82, w * 0.50, h * 0.85)
      ..quadraticBezierTo(w * 0.16, h * 0.82, w * 0.20, h * 0.46)
      ..close();
    canvas.drawPath(path, stroke);

    final eyePaint = Paint()..color = color;
    canvas.drawCircle(Offset(w * 0.37, h * 0.54), w * 0.048, eyePaint);
    canvas.drawCircle(Offset(w * 0.63, h * 0.54), w * 0.048, eyePaint);

    // Whiskers & soft mouth matching original Settings mascot
    final fine = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.048
      ..strokeCap = StrokeCap.round;
    final mouth = Path()
      ..moveTo(w * 0.44, h * 0.64)
      ..quadraticBezierTo(w * 0.50, h * 0.69, w * 0.50, h * 0.61)
      ..quadraticBezierTo(w * 0.50, h * 0.69, w * 0.56, h * 0.64);
    canvas.drawPath(mouth, fine);
    canvas.drawLine(Offset(w * 0.10, h * 0.56), Offset(w * 0.25, h * 0.58), fine);
    canvas.drawLine(Offset(w * 0.12, h * 0.65), Offset(w * 0.26, h * 0.63), fine);
    canvas.drawLine(Offset(w * 0.90, h * 0.56), Offset(w * 0.75, h * 0.58), fine);
    canvas.drawLine(Offset(w * 0.88, h * 0.65), Offset(w * 0.74, h * 0.63), fine);
  }

  @override
  bool shouldRepaint(covariant _CatAvatarPainter old) => old.color != color;
}
