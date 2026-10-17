import 'package:flutter_test/flutter_test.dart';
import 'package:parchi/core/config/env.dart';

void main() {
  Env parse({
    String url = 'https://abc.supabase.co',
    String anonKey = 'anon',
    String clientId = 'client.apps.googleusercontent.com',
    String env = 'prod',
  }) => Env.parse(
    supabaseUrl: url,
    supabaseAnonKey: anonKey,
    googleWebClientId: clientId,
    env: env,
  );

  Matcher throwsEnv(List<String> fragments) => throwsA(
    isA<EnvException>().having(
      (e) => e.problems.join('\n'),
      'problems',
      allOf(fragments.map(contains).toList()),
    ),
  );

  test('parses valid prod config', () {
    final env = parse();
    expect(env.env, AppEnv.prod);
    expect(env.isProd, isTrue);
  });

  test('lists every missing key at once', () {
    expect(
      () => parse(url: '', anonKey: '', clientId: ' ', env: ''),
      throwsEnv([
        'SUPABASE_URL',
        'SUPABASE_ANON_KEY',
        'GOOGLE_WEB_CLIENT_ID',
        'ENV',
      ]),
    );
  });

  test('rejects unknown ENV', () {
    expect(() => parse(env: 'staging'), throwsEnv(['ENV must be one of']));
  });

  test('allows http only in dev', () {
    expect(parse(url: 'http://10.0.2.2:54321', env: 'dev').env, AppEnv.dev);
    expect(
      () => parse(url: 'http://10.0.2.2:54321'),
      throwsEnv(['SUPABASE_URL must be an https URL']),
    );
  });

  test('error message never contains values', () {
    try {
      parse(url: 'not a url', anonKey: 'secret-anon');
      fail('expected EnvException');
    } on EnvException catch (e) {
      expect(e.toString(), isNot(contains('not a url')));
      expect(e.toString(), isNot(contains('secret-anon')));
    }
  });
}
