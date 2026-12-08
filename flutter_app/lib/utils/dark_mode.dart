import 'dart:typed_data';
import 'package:flutter/material.dart' as m;
import 'package:flutter/widgets.dart' hide Image;
import '../services/app_settings.dart';

/// Dark mode for the WHOLE app.
///
/// The app's colours are fixed constants, so instead of changing every colour we flip the
/// brightness of everything that is drawn (white -> dark, dark text -> light text) and keep
/// hue, so the pink / lavender brand colours stay pink / lavender.
/// Photos and logos are flipped back by [Image] below, so they keep their real colours.
class DarkMode {
  DarkMode._();

  /// brightness flip (applied to the whole app)
  static const ColorFilter flip = ColorFilter.matrix(<double>[
    0.5288, -1.3160, -0.1328, 0.0000, 258.6000, -0.3912, -0.3960, -0.1328, 0.0000, 258.6000, -0.3912, -1.3160, 0.7872, 0.0000, 258.6000, 0.0000, 0.0000, 0.0000, 1.0000, 0.0000
  ]);

  /// exact opposite of [flip] - used for photos so they look normal inside the dark app
  static const ColorFilter restore = ColorFilter.matrix(<double>[
    0.6248, -1.5548, -0.1570, 0.0000, 281.0870, -0.4622, -0.4678, -0.1570, 0.0000, 281.0870, -0.4622, -1.5548, 0.9300, 0.0000, 281.0870, 0.0000, 0.0000, 0.0000, 1.0000, 0.0000
  ]);

  /// Wrap the whole app (call from MaterialApp.builder).
  static Widget wrap(Widget child) {
    if (!AppSettings.instance.isDark) return child;
    return ColorFiltered(colorFilter: flip, child: child);
  }
}

/// Drop-in replacement for Flutter's `Image` (only the constructors this app uses).
/// In dark mode the picture is flipped back so photos are not shown as negatives.
///
/// Usage in a file:  import 'package:flutter/material.dart' hide Image;
///                   import '../utils/dark_mode.dart';
class Image {
  Image._();

  static Widget _fix(Widget w) => AppSettings.instance.isDark
      ? ColorFiltered(colorFilter: DarkMode.restore, child: w)
      : w;

  /// From an ImageProvider (NetworkImage / MemoryImage ...)
  static Widget provider(
    ImageProvider image, {
    double? width,
    double? height,
    BoxFit? fit,
    bool gaplessPlayback = false,
  }) =>
      _fix(m.Image(
          image: image, width: width, height: height, fit: fit, gaplessPlayback: gaplessPlayback));

  static Widget network(
    String src, {
    Key? key,
    double? width,
    double? height,
    BoxFit? fit,
    Alignment alignment = Alignment.center,
    Color? color,
    bool gaplessPlayback = false,
    ImageErrorWidgetBuilder? errorBuilder,
    ImageLoadingBuilder? loadingBuilder,
  }) =>
      _fix(m.Image.network(src,
          key: key,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          color: color,
          gaplessPlayback: gaplessPlayback,
          errorBuilder: errorBuilder,
          loadingBuilder: loadingBuilder));

  static Widget memory(
    Uint8List bytes, {
    Key? key,
    double? width,
    double? height,
    BoxFit? fit,
    Alignment alignment = Alignment.center,
    Color? color,
    bool gaplessPlayback = false,
    ImageErrorWidgetBuilder? errorBuilder,
  }) =>
      _fix(m.Image.memory(bytes,
          key: key,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          color: color,
          gaplessPlayback: gaplessPlayback,
          errorBuilder: errorBuilder));

  static Widget asset(
    String name, {
    Key? key,
    double? width,
    double? height,
    BoxFit? fit,
    Alignment alignment = Alignment.center,
    Color? color,
    ImageErrorWidgetBuilder? errorBuilder,
  }) =>
      _fix(m.Image.asset(name,
          key: key,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          color: color,
          errorBuilder: errorBuilder));
}
