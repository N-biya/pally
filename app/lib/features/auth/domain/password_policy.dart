/// Client-side password rules (SEC §2): at least 8 characters and not a
/// common password. The server also enforces the minimum length.
///
/// The list covers the most-used passwords of 8+ characters worldwide and
/// common Pakistan-specific ones. SEC §2 asks for a top-10k list; swapping
/// in a bigger bundled file is a drop-in change to the `_common` set.
enum PasswordProblem { tooShort, tooCommon }

abstract final class PasswordPolicy {
  static const minLength = 8;

  /// Null when the password is acceptable.
  static PasswordProblem? check(String password, {String? email}) {
    if (password.length < minLength) return PasswordProblem.tooShort;
    final lower = password.toLowerCase();
    if (_common.contains(lower)) return PasswordProblem.tooCommon;
    if (RegExp(r'^(.)\1+$').hasMatch(lower)) return PasswordProblem.tooCommon;
    if (_isSequence(lower)) return PasswordProblem.tooCommon;
    final local = email?.split('@').first.toLowerCase();
    if (local != null && local.length >= 4 && lower.contains(local)) {
      return PasswordProblem.tooCommon;
    }
    return null;
  }

  /// "12345678", "abcdefgh", "87654321"…
  static bool _isSequence(String s) {
    var up = true;
    var down = true;
    for (var i = 1; i < s.length; i++) {
      final d = s.codeUnitAt(i) - s.codeUnitAt(i - 1);
      up &= d == 1;
      down &= d == -1;
    }
    return up || down;
  }

  static const Set<String> _common = {
    'password',
    'password1',
    'password12',
    'password123',
    'password1234',
    'passw0rd',
    'p@ssw0rd',
    'p@ssword',
    'pass1234',
    'passpass',
    '12345678',
    '123456789',
    '1234567890',
    '0123456789',
    '11111111',
    '00000000',
    '88888888',
    '12341234',
    '11223344',
    '12121212',
    '123123123',
    '1q2w3e4r',
    '1q2w3e4r5t',
    '1qaz2wsx',
    'zaq12wsx',
    'qwertyui',
    'qwertyuiop',
    'qwerty123',
    'qwerty12',
    'asdfghjk',
    'asdfghjkl',
    'zxcvbnm1',
    'abcd1234',
    'abc12345',
    'abcdef12',
    'a1b2c3d4',
    'aa123456',
    'iloveyou',
    'iloveyou1',
    'sunshine',
    'princess',
    'football',
    'baseball',
    'welcome1',
    'welcome123',
    'superman',
    'trustno1',
    'whatever',
    'starwars',
    'computer',
    'michelle',
    'jennifer',
    'danielle',
    'liverpool',
    'chelsea1',
    'charlie1',
    'letmein1',
    'master123',
    'dragon123',
    'monkey123',
    'shadow123',
    'football1',
    'baseball1',
    'q1w2e3r4',
    'q1w2e3r4t5',
    'changeme',
    'internet',
    'samsung1',
    'iphone123',
    'google123',
    'facebook',
    'facebook1',
    'whatsapp',
    'whatsapp1',
    'instagram',
    'pakistan',
    'pakistan1',
    'pakistan123',
    'pakistan786',
    'pakistan92',
    'karachi1',
    'karachi123',
    'lahore123',
    'islamabad',
    'peshawar',
    'rawalpindi',
    'faisalabad',
    'multan123',
    'quetta123',
    'sialkot1',
    'muhammad',
    'muhammad1',
    'mohammad',
    'mohammed',
    'mohammad786',
    'muhammad786',
    'allah786',
    'allahisone',
    'bismillah',
    'bismillah786',
    'subhanallah',
    'alhamdulillah',
    'mashallah',
    'inshallah',
    'imrankhan',
    'cricket1',
    'cricket123',
    'shahidafridi',
    'babarazam',
    'iloveallah',
    'mypassword',
    'parchi123',
    'parchiapp',
    'mybusiness',
    'cakes123',
    'bakery123',
    'love1234',
    'lovely123',
    'jannat123',
  };
}
