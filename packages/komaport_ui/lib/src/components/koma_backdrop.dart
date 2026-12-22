// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:komaport_ui/src/theme/koma_theme.dart';

/// Monochrome studio backdrop inspired by LockBox:
/// - Dark mode: deep graphite studio gradient (`#0E1015 -> #07080B -> #030305`)
/// - Light mode: crisp alabaster studio gradient (`#F8F9FC -> #F0F2F7 -> #E8ECF4`)
///
/// Gives Liquid Glass surfaces clean depth and contrast without noisy blobs
/// or decorative color tinting.
final class KomaBackdrop extends StatelessWidget {
  const KomaBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final KomaPalette p = KomaPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topCenter,
          end: AlignmentDirectional.bottomCenter,
          colors: <Color>[p.backdropTop, p.backdropMid, p.backdropBottom],
          stops: const <double>[0.0, 0.52, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const AlignmentDirectional(-0.55, -0.75),
                  radius: 1.2,
                  colors: <Color>[p.backdropGlow, Colors.transparent],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
