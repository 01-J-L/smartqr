import 'package:flutter/material.dart';

/// Root navigator key so code living outside the widget tree (session
/// timeout, notification taps) can still navigate the app.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
