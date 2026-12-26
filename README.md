# LingoMeet — Canlı Çeviri & Seslendirmeli Görüntülü Toplantı

Flutter + Firebase Firestore + WebRTC tabanlı, 5 kişiye kadar görüntülü toplantı, anlık çeviri, canlı altyazı ve isteğe bağlı sesli dublaj (TTS) uygulaması.

## Özellikler
- **Benzersiz Toplantı Kodu:** Tek tıkla benzersiz kod (`XXX-XXX-XXX`) üretip 4 kişiyle (toplam 5 katılımcı) paylaşma.
- **HD Görüntülü & Sesli Görüşme:** WebRTC Mesh mimarisi (Web/Chrome, Android, iOS uyumlu).
- **Mikrofon & Kamera Kontrolü:** Toplantı öncesi (Lobi) ve toplantı içinde anlık aç/kapat + kamera çevirme.
- **Toplantı Sahibi Yetkisi:** Toplantı sahibi görüşmeyi herkes için tek tuşla sonlandırabilir.
- **Canlı Çeviri + Altyazı + Seslendirme (Dublaj):**
  - 9 dil desteği: Türkçe, İngilizce, Almanca, Fransızca, İspanyolca, Arapça, Rusça, Japonca, İtalyanca.
  - Seslendirme (Dublaj) tek tuşla kapatılıp açılabilir (kapalıyken normal Google Meet gibi orijinal sesle Türkçe-Türkçe görüşülür).
- **Ek Özellikler:** Otomatik çevirili canlı sohbet, ekran paylaşımı, el kaldırma, anlık emoji tepkileri, toplantı sayacı, son toplantılar geçmişi.

---

## 1. Bilgisayarda (Chrome) Hemen Çalıştırma
VS Code terminalinde proje klasöründeyken:
```bash
flutter run -d chrome
```
> Firebase henüz bağlanmadıysa uygulama otomatik olarak **Demo Mod**'da açılır; kamera, mikrofon, çeviri, seslendirme, 5 kişilik ızgara testi ve tüm arayüzü anında deneyebilirsiniz.

---

## 2. Gerçek Çoklu Cihaz (Firebase) Kurulumu
Farklı cihazların (Chrome + iOS + Android) aynı toplantı koduyla birbirine bağlanması için:

1. [Firebase Console](https://console.firebase.google.com/) üzerinden yeni bir proje oluşturun.
2. **Firestore Database** > **Create database** > Test Mode ile başlatın.
3. Proje klasöründe terminalde şu komutları çalıştırın:
```bash
dart pub global activate flutterfire_cli
flutterfire configure
```
4. `lib/firebase_options.dart` dosyası otomatik güncellenir. Uygulamayı yeniden başlattığınızda üstteki rozet **Firebase** (yeşil) olur ve farklı cihazlardan aynı kodla görüntülü bağlanabilirsiniz.

---

## 3. iOS ve Android Test Rehberi

### Android Cihazda Test (Windows'tan doğrudan)
- Android telefonda *Geliştirici Seçenekleri > USB Hata Ayıklama* açın, kabloyla bağlayın ve çalıştırın:
```bash
flutter run
```

### iOS Cihazda Test
- **Yöntem A (Windows'tan en hızlı yol — Safari/WebRTC):**
  Projeyi `flutter build web` ile derleyip Firebase Hosting (`firebase deploy --only hosting`) ile HTTPS linkine yayınlayın. iPhone'unuzda Safari'den bu linki açtığınızda hem kamera/mikrofon hem canlı çeviri hem de Android/Chrome ile karşılıklı görüntülü görüşme anında çalışır!
- **Yöntem B (Native iOS uygulaması):**
  Native `.ipa` / Xcode derlemesi için macOS + Xcode gerekir (veya Windows'tan ücretsiz **Codemagic** / GitHub Actions macOS runner ile build alabilirsiniz). `ios/Runner/Info.plist` kamera, mikrofon ve konuşma tanıma izinleri hazır olarak eklenmiştir.
