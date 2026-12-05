import 'package:material_ui/material_ui.dart';

/// Official ChenJian (陈笺) brand logo widget.
/// Set [showWordmark] to true for full seal + CHENJIAN lockup, or false for compact icon mark.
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
    final asset = showWordmark
        ? 'assets/logo/chenjian_logo.png'
        : 'assets/logo/chenjian_mark.png';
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
