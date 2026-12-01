import '../domain/auth_failure.dart';

abstract final class AuthStrings {
  static const loginHeadline1 = 'Planla, Organize Et,';
  static const loginHeadline2 = 'Birlikte Yaşa.';
  static const loginSubtitle =
      'Buluşmalarını, etkinliklerini ve masraflarını tek uygulamada yönet.';
  static const email = 'E-posta';
  static const password = 'Şifre';
  static const passwordRepeat = 'Şifre (Tekrar)';
  static const fullName = 'Ad Soyad';
  static const showPassword = 'Şifreyi göster';
  static const hidePassword = 'Şifreyi gizle';
  static const forgotPasswordLink = 'Şifremi Unuttum?';
  static const signInButton = 'Giriş Yap';
  static const sessionExpired = 'Oturumun sona erdi, lütfen tekrar giriş yap';
  static const noAccount = 'Hesabın yok mu? ';
  static const signUpLink = 'Kayıt Ol';

  static const signUpTitle1 = 'Hesap ';
  static const signUpTitle2 = 'Oluştur';
  static const signUpSubtitle =
      'Hemen hesap oluştur, etkinliklerini organize etmeye başla.';
  static const featurePlan = 'Etkinlik Planla';
  static const featureInvite = 'Davet Et';
  static const featureTasks = 'Görev Dağıt';
  static const featureExpenses = 'Masraf Paylaş';
  static const termsOfUse = 'Kullanım Koşulları';
  static const privacyPolicy = 'Gizlilik Politikası';
  static const termsSuffix = "'nı ve ";
  static const privacySuffix = "'nı kabul ediyorum.";
  static const signUpButton = 'Hesap Oluştur';
  static const haveAccount = 'Zaten hesabın var mı? ';
  static const signInLink = 'Giriş Yap';
  static const back = 'Geri';

  static const forgotTitle = 'Şifremi Unuttum';
  static const forgotBody =
      'Hesabına kayıtlı e-posta adresini yaz, sana şifre sıfırlama '
      'bağlantısı gönderelim.';
  static const forgotButton = 'Bağlantı Gönder';
  static const forgotSentTitle = 'E-postanı kontrol et';
  static const forgotSentBody =
      'Bu adres kayıtlıysa şifre sıfırlama bağlantısını gönderdik. '
      'Gelen kutunu (ve gereksiz klasörünü) kontrol et, bağlantıyı bu '
      'telefonda aç.';
  static const backToLogin = 'Girişe Dön';

  static const newPassword = 'Yeni şifre';
  static const newPasswordRepeat = 'Yeni şifre (tekrar)';
  static const resetTitle = 'Yeni Şifre Belirle';
  static const resetBody =
      'Yeni şifreni iki kez yaz. Güvenliğin için diğer cihazlardaki '
      'oturumların kapatılacak.';
  static const resetButton = 'Şifreyi Kaydet';
  static const resetCancel = 'Vazgeç';
  static const resetDone = 'Şifren güncellendi.';
  static const resetLinkFailed =
      'Sıfırlama bağlantısı geçersiz ya da süresi dolmuş. Yeni bir bağlantı '
      'iste ve aynı telefonda aç.';

  static const fullNameRequired = 'Ad soyad gerekli.';
  static const emailRequired = 'E-posta gerekli.';
  static const emailInvalid = 'Geçerli bir e-posta adresi gir.';
  static const passwordRequired = 'Şifre gerekli.';
  static const passwordTooShort =
      'Şifre en az $minPasswordLength karakter olmalı.';
  static const passwordSame = 'Yeni şifre eskisinden farklı olmalı.';
  static const fullNameInvalid = 'Ad soyad 1-100 karakter olmalı.';
  static const passwordRepeatRequired = 'Şifreni tekrar gir.';
  static const passwordsDontMatch = 'Şifreler eşleşmiyor.';
  static const termsRequired = 'Devam etmek için koşulları kabul etmelisin.';

  static String failure(AuthFailure failure) => switch (failure) {
    InvalidCredentials() => 'E-posta veya şifre hatalı.',
    EmailAlreadyUsed() => 'Bu e-posta adresiyle zaten bir hesap var.',
    WeakPassword() => passwordTooShort,
    SamePassword() => passwordSame,
    SessionEnded() => sessionExpired,
    InvalidFullName() => fullNameInvalid,
    TooManyAttempts() =>
      'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.',
    EmailConfirmationRequired() =>
      'Hesabın oluşturuldu. Giriş yapmadan önce e-postana gelen bağlantıyla '
          'adresini doğrula.',
    NetworkFailure() =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.',
    UnknownAuthFailure() => 'Bir şeyler ters gitti. Lütfen tekrar dene.',
  };
}
