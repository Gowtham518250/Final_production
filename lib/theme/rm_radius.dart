import 'package:flutter/widgets.dart';

abstract final class RmRadius {
  static const double small = 6;
  static const double medium = 8;
  static const double large = 12;

  static BorderRadius get input => BorderRadius.circular(small);
  static BorderRadius get card => BorderRadius.circular(medium);
  static BorderRadius get sheet => BorderRadius.circular(large);
  static BorderRadius get mediumRadius => BorderRadius.circular(medium);
}
