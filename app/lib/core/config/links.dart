/// Public web pages (REL-02), from the `PRIVACY_URL` define in
/// `env/<env>.json`. Empty until the site in `site/` is hosted; the app then
/// hides the link rather than opening a dead page.
const privacyPolicyUrl = String.fromEnvironment('PRIVACY_URL');
