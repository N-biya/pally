import 'package:flutter/material.dart';

/// Shown briefly while supabase_flutter exchanges an email link's code for
/// a session; the start redirect then takes the user onwards.
class AuthCallbackScreen extends StatelessWidget {
  const AuthCallbackScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
