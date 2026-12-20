import 'package:flutter/widgets.dart';

/// The Tidespeed brand mark shown in the primary rail and on the login
/// screen. It reuses the app icon asset so the in-app mark can never drift
/// from the launcher / taskbar icon again.
class TidespeedAppMark extends StatelessWidget {
  const TidespeedAppMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tidespeed',
      image: true,
      child: Image.asset(
        'assets/icon/icon_512.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }
}
