// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

/// Standard iOS 26 inset-grouped card corner shape (`16pt` superellipse)
/// shared across all solid `GlassGroupedSection` cards.
const LiquidShape komaSectionShape = LiquidRoundedSuperellipse(borderRadius: 16);

/// Creates a uniform directional hairline border without calling `Border.all`.
BorderDirectional komaBorder(Color color, {double width = 0.75}) {
  final side = BorderSide(color: color, width: width);
  return BorderDirectional(top: side, bottom: side, start: side, end: side);
}
