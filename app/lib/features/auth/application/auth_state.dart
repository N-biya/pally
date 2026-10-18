import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Every Supabase auth event (sign in/out, token refresh, recovery).
final authStateChangesProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges,
);

/// True after a password-reset link opened the app, until a new password
/// is saved. The reset screen shows the "new password" form while true.
class PasswordRecovery extends Notifier<bool> {
  @override
  bool build() {
    ref.listen(authStateChangesProvider, (_, next) {
      if (next.value?.event == AuthChangeEvent.passwordRecovery) {
        state = true;
      }
    });
    return false;
  }

  void done() => state = false;
}

final passwordRecoveryProvider = NotifierProvider<PasswordRecovery, bool>(
  PasswordRecovery.new,
);
