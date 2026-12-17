import 'package:flutter_test/flutter_test.dart';
import 'package:webview/features/browser/domain/google_sign_in.dart';

void main() {
  test('nhận ra trang đăng nhập Google', () {
    expect(GoogleSignIn.isAuthPage(Uri.parse('https://accounts.google.com/o/oauth2/v2/auth?x=1')), isTrue);
    expect(GoogleSignIn.isAuthPage(Uri.parse('https://accounts.google.com.vn/accounts/SetSID')), isTrue);
    expect(GoogleSignIn.isAuthPage(Uri.parse('https://myaccount.google.com/')), isTrue);
    expect(GoogleSignIn.isAuthPage(Uri.parse('https://forum.dichtienghoa.com/auth/google')), isFalse);
    expect(GoogleSignIn.isAuthPage(Uri.parse('https://evilgoogle.com/')), isFalse);
    expect(GoogleSignIn.isAuthPage(Uri.parse('intent://accounts.google.com')), isFalse);
  });

  test('Android: bỏ dấu hiệu WebView, giữ phiên bản Chrome', () {
    const wv =
        'Mozilla/5.0 (Linux; Android 14; sdk_gphone64_x86_64 Build/UE1A.230829.036; wv) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Version/4.0 Chrome/124.0.6367.219 Mobile Safari/537.36';
    final ua = GoogleSignIn.userAgent(wv);
    expect(ua, contains('Chrome/124.0.0.0'));
    expect(ua, isNot(contains('; wv')));
    expect(ua, isNot(contains('Version/')));
  });

  test('iOS: thêm Version/ và Safari/', () {
    const wk =
        'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148';
    expect(
      GoogleSignIn.userAgent(wk),
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
      'Version/17.4 Mobile/15E148 Safari/604.1',
    );
  });
}
