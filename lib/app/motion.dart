import 'package:material_ui/material_ui.dart';

/// Shared motion cadence. Input and financial writes never wait for animation.
abstract final class AppMotion {
  static const touch = Duration(milliseconds: 120);
  static const change = Duration(milliseconds: 180);
  static const open = Duration(milliseconds: 220);
  static const close = Duration(milliseconds: 140);
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve settle = Curves.easeInOutCubic;
  // Route controllers reverse from 1 to 0; flip the exit curve for that timeline.
  static const Curve reverseExit = FlippedCurve(exit);

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ??
      WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .disableAnimations;

  static Duration duration(BuildContext context, Duration value) =>
      reduced(context) ? Duration.zero : value;

  static AnimationStyle overlay(BuildContext context, {bool sheet = false}) =>
      reduced(context)
      ? AnimationStyle.noAnimation
      : AnimationStyle(
          duration: sheet ? open : change,
          reverseDuration: close,
          curve: enter,
          reverseCurve: reverseExit,
        );
}
