import 'package:flutter/material.dart';

/// Unified Art-First scaffold mounted strictly via [Positioned] onto our
/// blank AAA `vault_clean_template.jpg` (or `research_tree_template.jpg`).
/// Zero programmed AppBar chrome — title, optional leading actions, back arrow,
/// and full-height scrollable vault sit dead-center inside the painted frame.
class AaaVaultScaffold extends StatelessWidget {
  const AaaVaultScaffold({
    required this.title,
    required this.child,
    this.templateAsset = 'assets/images/ui/vault_clean_template.jpg',
    this.leadingActions,
    this.onBack,
    this.resizeToAvoidBottomInset = true,
    this.vaultPadding = const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    super.key,
  });

  final String title;
  final Widget child;
  final String templateAsset;
  final List<Widget>? leadingActions;
  final VoidCallback? onBack;
  final bool resizeToAvoidBottomInset;
  final EdgeInsetsGeometry vaultPadding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // 1. Blank AAA Full-Height Vault Template
              Image.asset(
                templateAsset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const ColoredBox(color: Color(0xFF0A101D)),
              ),

              // 2. Optional Top-Left Actions
              if (leadingActions != null && leadingActions!.isNotEmpty)
                Positioned(
                  left: w * 0.02,
                  top: h * 0.014,
                  height: h * 0.060,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: leadingActions!,
                  ),
                ),

              // 3. Top Header Title
              Positioned(
                left: w * 0.16,
                right: w * 0.16,
                top: h * 0.014,
                height: h * 0.058,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFFFFE7A0),
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        shadows: <Shadow>[
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Top-Right Back Button (seated inside painted chamfered square)
              Positioned(
                left: w * 0.862,
                top: h * 0.016,
                width: w * 0.120,
                height: h * 0.056,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(10),
                    child: const Center(
                      child: Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFFFE59A),
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),

              // 5. Full-Height Clean Vault Content Area
              Positioned(
                left: w * 0.056,
                right: w * 0.056,
                top: h * 0.150,
                bottom: h * 0.036,
                child: Padding(
                  padding: vaultPadding,
                  child: child,
                ),
              ),
            ],
          );
        },
        ),
      ),
    );
  }
}
