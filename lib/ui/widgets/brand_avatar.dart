import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand_catalog.dart';

/// Crisp offline Brand Logo Avatar:
/// 1. Custom uploaded image (`customLogoBase64`), if set
/// 2. Official vector SVG or typographic mark from [BrandCatalog]
/// 3. Clean deterministic monogram fallback
class BrandAvatar extends StatelessWidget {
  const BrandAvatar({
    super.key,
    required this.serviceName,
    required this.brandKey,
    this.customLogoBase64,
    this.size = 40,
  });

  final String serviceName;
  final String brandKey;
  final String? customLogoBase64;
  final double size;

  static const List<Color> _fallbackPalette = <Color>[
    Color(0xFF2B4C59),
    Color(0xFF4A5842),
    Color(0xFF6B443B),
    Color(0xFF47425E),
    Color(0xFF635338),
    Color(0xFF2F5249),
  ];

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.26);

    if (customLogoBase64 != null && customLogoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(customLogoBase64!);
        return ClipRRect(
          borderRadius: radius,
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      } catch (_) {}
    }

    final spec = BrandCatalog.byKey(brandKey) ?? BrandCatalog.detect(serviceName);

    // Special white card container for multi-color Google & Microsoft marks
    if (spec != null && (spec.key == 'google' || spec.key == 'microsoft')) {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: Theme.of(context).colorScheme.outline,
            width: 1,
          ),
        ),
        child: SvgPicture.string(
          spec.fullSvg!,
          width: size * 0.64,
          height: size * 0.64,
        ),
      );
    }

    if (spec != null) {
      final bg = Color(spec.hexColor);
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
        ),
        child: spec.fullSvg != null
            ? Padding(
                padding: EdgeInsets.all(size * 0.19),
                child: SvgPicture.string(
                  spec.fullSvg!,
                  width: size * 0.62,
                  height: size * 0.62,
                ),
              )
            : Text(
                spec.shortMark ?? _initials(spec.name),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.31,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
      );
    }

    final trimmed = serviceName.trim();
    final hash = trimmed.codeUnits.fold<int>(0, (a, b) => a + b);
    final fallbackBg = _fallbackPalette[hash % _fallbackPalette.length];

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fallbackBg,
        borderRadius: radius,
      ),
      child: Text(
        _initials(trimmed),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  static String _initials(String name) {
    if (name.isEmpty) return '?';
    final words = name
        .trim()
        .split(RegExp(r'[\s\-_/]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return words.first.substring(0, words.first.length >= 2 ? 2 : 1).toUpperCase();
  }
}
