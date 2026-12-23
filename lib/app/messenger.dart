import 'package:flutter/material.dart';

/// Lets code outside a screen (for example the splash start-up check) show a
/// SnackBar on whichever screen is open.
final appMessenger = GlobalKey<ScaffoldMessengerState>();
