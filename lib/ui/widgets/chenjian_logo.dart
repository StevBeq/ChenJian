import 'package:material_ui/material_ui.dart';

/// Official ChenJian (陈笺) brand logo widget.
/// Automatically adapts between Light ("Kertas Jian") and Dark ("Malam Tinta") themes.
class ChenJianLogo extends StatelessWidget {
  const ChenJianLogo({
    super.key,
    this.size = 40,
    this.showWordmark = false,
  });

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final asset = switch ((showWordmark, isDark)) {
      (true, true) => 'assets/logo/chenjian_logo_dark.png',
      (true, false) => 'assets/logo/chenjian_logo.png',
      (false, true) => 'assets/logo/chenjian_mark_dark.png',
      (false, false) => 'assets/logo/chenjian_mark.png',
    };
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      isAntiAlias: true,
    );
  }
}
