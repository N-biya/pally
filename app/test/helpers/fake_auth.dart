import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mocktail/mocktail.dart';
import 'package:parchi/core/config/env.dart';
import 'package:parchi/features/auth/data/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

/// A signed-out auth repository with a controllable event stream, so
/// widgets that read auth state build without a real Supabase client.
({MockAuthRepository repo, StreamController<AuthState> events})
fakeAuthRepository() {
  final repo = MockAuthRepository();
  final events = StreamController<AuthState>.broadcast();
  when(() => repo.authStateChanges).thenAnswer((_) => events.stream);
  when(() => repo.currentSession).thenReturn(null);
  when(() => repo.currentUser).thenReturn(null);
  return (repo: repo, events: events);
}

/// Provider override list for tests that build auth screens.
List<Override> authOverrides(MockAuthRepository repo) => [
  authRepositoryProvider.overrideWithValue(repo),
  googleSignInReadyProvider.overrideWithValue(true),
];
