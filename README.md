# Simgeç 1.0

Apple Silicon ve macOS 27.3 için yerel SwiftUI uygulaması. Menü çubuğunda “Sistem ve Uygulama Korumasını Geçersiz Kılma kullanılıyor” adıyla görünen küçük simgeyi hedefler. Büyük Canlı Etkinlik kartı, müzik ve iPhone bildirimleri için ayar değiştirmez.

**Yalnızca bu sistem simgesi etkilenir.** Diğer uygulamaların menü çubuğu simgeleri yerinde kalır. Sistem simgesi gizliyken yeni uygulamaların da Mac’i denetlediğini gösteren uyarı görünmez.

## Kurulum

Apple Silicon ve macOS 27.3 veya üzeri gerekir. [Son sürümdeki ZIP dosyasını](https://github.com/skyeso/simgec-macos/releases/latest) açıp Simgeç’i Uygulamalar klasörüne taşıyabilir veya Homebrew ile kurabilirsin.

```sh
brew tap skyeso/tap
brew install --cask skyeso/tap/simgec
```

Güncellemek için `brew upgrade --cask skyeso/tap/simgec` kullan. Kaldırmak için önce gerekirse **Geri al** düğmesine bas, sonra `brew uninstall --cask skyeso/tap/simgec` çalıştır.

## Kullanım

1. Sistem Ayarları → Menü Çubuğu → Canlı Etkinlikler bölümünde “Sistem ve Uygulama Korumasını Geçersiz Kılma” kapalı olmalı.
2. Simgeç’i aç. Bir ayarı değiştirmek için “Simgeyi gizle” düğmesine basıp onayla. Bu, yeni uygulamalar dahil tüm uygulamalar için bu uyarının görünürlüğünü etkiler. Uygulamaların Mac’i denetleme izinleri değişmez.
3. Açılan izin penceresinde yalnızca Denetim Merkezi’nin seçili Preferences klasörüne erişim ver. macOS başka uygulamaların verilerine erişim için ek bir izin sorabilir. Tam Disk Erişimi veya bilgisayarı denetleme yetkisi gerekmez.
4. Kayıt mesajından sonra menü çubuğunu kontrol et. Simgeç menü tercihinin yeniden okunabildiğini kontrol eder. Ekranı incelemez. Simge kalırsa veya uyandırma sonrası geri gelirse “Yeniden uygula” düğmesini kullanabilirsin.

## Geri alma

Uygulamayı silmeden önce “Geri al” düğmesini kullan. Simgeç yalnızca söz konusu öğenin ilk izin değerini kendi tercihlerinde saklar. İlk başta bir kayıt yoksa eklediği kaydı kaldırır. İlk değer zaten gizli ise geri alma da bu değeri korur. Görünümün yenilenmesi için oturumu yeniden açmak gerekebilir. Uygulamayı silmek tek başına ayarı geri almaz.

## Sınırlar

- Uygulama açılır açılmaz hiçbir menü değişikliği yapmaz. İşlem için düğmeye basılması gerekir. Pencere kapatılınca çıkar. Kendini giriş öğelerine eklemez ve ağ bağlantısı kurmaz.
- Denetim Merkezi’nin belgelenmemiş liste biçimi macOS sürümlerinde değişebilir. Liste okunamıyorsa, tanınmıyorsa veya hedefin birden fazla kaydı varsa işlem durur. Liste yeniden yazılmadan önce başka değişiklik olup olmadığı kontrol edilir. Bu işlem işletim sistemi düzeyinde atomik değildir.
- Uygulama çalıştırılmadan derlendi. Gerçek menü çubuğunda sonuç, izin akışı ve geri alma denenmedi. Paket yerel ad hoc imzalıdır ve Apple noter onayı yoktur.

## Derleme

macOS 27.3 SDK ve Swift 6.4 bulunan Apple Command Line Tools ile proje klasöründe `./build.sh` çalıştır. Derleme çıktısı `build/Simgeç.app` konumuna kaydedilir. Betik uygulamayı başlatmaz. Simge hazır olarak dahildir. İstenirse yalnızca simgeyi yeniden üretmek için `swift Assets/DrawIcon.swift` kullanılabilir.

Liste biçimi ve yeniden uygulama davranışında [Disbar](https://github.com/stuible/disbar/tree/e47ed4cf269e6ebd99f62ef37fa2b36ace025d10) projesinden yararlanıldı. Josh Stuible’ın MIT lisansı LICENSE-Disbar.txt içinde yer alır.
