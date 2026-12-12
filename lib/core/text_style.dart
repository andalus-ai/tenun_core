import 'dart:ui';

import 'json_value.dart';

enum TenunFontStyle { normal, italic, oblique }

enum Align { top, middle, bottom }

class ChartTextStyle {
  final String color;
  final TenunFontStyle? fontStyle;
  final FontWeight? fontWeight;
  final String? fontFamily;
  final double? fontSize;
  final Align? align;
  final Align? verticalAlign;
  final double? lineHeight;
  final String? backgroundColor;
  final String? borderColor;
  final double? borderWidth;
  final double? borderRadius;
  final double? padding;

  ChartTextStyle({
    this.color = 'black',
    this.fontStyle = TenunFontStyle.normal,
    this.fontWeight = FontWeight.normal,
    this.fontFamily = 'sans-serif',
    this.fontSize = 12.0,
    this.align = Align.middle,
    this.verticalAlign = Align.middle,
    this.lineHeight = 1.2,
    this.backgroundColor = 'transparent',
    this.borderColor = 'black',
    this.borderWidth = 0.0,
    this.borderRadius = 0.0,
    this.padding = 0.0,
  });

  factory ChartTextStyle.fromJson(Object? raw) {
    if (raw is ChartTextStyle) return raw;
    final json = JsonValue.map(raw) ?? const <String, dynamic>{};
    return ChartTextStyle(
      color: JsonValue.string(json['color']) ?? 'black',
      fontStyle: JsonValue.enumValue(TenunFontStyle.values, json['fontStyle']),
      fontWeight: _fontWeightFromJson(json['fontWeight']),
      fontFamily: JsonValue.string(json['fontFamily']) ?? 'sans-serif',
      fontSize: JsonValue.doubleOrNull(json['fontSize']),
      align: JsonValue.enumValue(Align.values, json['align']),
      verticalAlign: JsonValue.enumValue(Align.values, json['verticalAlign']),
      lineHeight: JsonValue.doubleOrNull(json['lineHeight']),
      backgroundColor:
          JsonValue.string(json['backgroundColor']) ?? 'transparent',
      borderColor: JsonValue.string(json['borderColor']) ?? 'black',
      borderWidth: JsonValue.doubleOrNull(json['borderWidth']),
      borderRadius: JsonValue.doubleOrNull(json['borderRadius']),
      padding: JsonValue.doubleOrNull(json['padding']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'color': color,
      'fontStyle': fontStyle,
      'fontWeight': fontWeight,
      'fontFamily': fontFamily,
      'fontSize': fontSize,
      'align': align,
      'verticalAlign': verticalAlign,
      'lineHeight': lineHeight,
      'backgroundColor': backgroundColor,
      'borderColor': borderColor,
      'borderWidth': borderWidth,
      'borderRadius': borderRadius,
      'padding': padding,
    };
  }

  @override
  String toString() {
    return 'ChartTextStyle('
        'color: $color, '
        'fontStyle: $fontStyle, '
        'fontWeight: $fontWeight, '
        'fontFamily: $fontFamily, '
        'fontSize: $fontSize, '
        'align: $align, '
        'verticalAlign: $verticalAlign, '
        'lineHeight: $lineHeight, '
        'backgroundColor: $backgroundColor, '
        'borderColor: $borderColor, '
        'borderWidth: $borderWidth, '
        'borderRadius: $borderRadius, '
        'padding: $padding'
        ')';
  }
}


FontWeight? _fontWeightFromJson(Object? raw) {
  if (raw is FontWeight) return raw;
  final value = raw?.toString().trim().toLowerCase();
  return switch (value) {
    '100' || 'w100' || 'thin' => FontWeight.w100,
    '200' || 'w200' || 'extra-light' || 'extralight' => FontWeight.w200,
    '300' || 'w300' || 'light' => FontWeight.w300,
    '400' || 'w400' || 'normal' || 'regular' => FontWeight.w400,
    '500' || 'w500' || 'medium' => FontWeight.w500,
    '600' || 'w600' || 'semi-bold' || 'semibold' => FontWeight.w600,
    '700' || 'w700' || 'bold' => FontWeight.w700,
    '800' || 'w800' || 'extra-bold' || 'extrabold' => FontWeight.w800,
    '900' || 'w900' || 'black' || 'heavy' => FontWeight.w900,
    _ => null,
  };
}
