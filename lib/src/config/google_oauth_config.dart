abstract final class GoogleOAuthConfig {
  static const List<String> gmailReadOnlyScopes = [
    // Android Sign-In already requests the account address. The access
    // token only needs the Gmail read scope.
    'https://www.googleapis.com/auth/gmail.readonly',
  ];
}
