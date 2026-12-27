# Pinhane (kişisel)

HomeKit ve Matter cihazlarının kurulum kodlarını fiziksel kart/etiket yerine iPhone'da saklayan, **sunucusuz ve ücretsiz** bir iOS uygulaması.

- Supabase, Firebase vb. hiçbir arka uç yok; tüm veriler cihazda (SwiftData).
- CloudKit eşitlemesi varsayılan olarak kapalıdır. Açmak için Apple yetkilendirmesi, kapsayıcı ve imza profili gerekir.
- JSON yedeği iCloud Drive veya Google Drive'a Dosyalar uygulaması üzerinden kaydedilir.

## Özellikler

- **Kamera ile tarama** (VisionKit): `X-HM://` HomeKit QR kodları, `MT:` Matter QR kodları ve etiketteki 8 haneli (`123-45-678`) ya da Matter 11 haneli (`1234-567-8901`) metin kodları.
- **Fotoğraftan okuma**: ekran görüntüsü ya da etiket fotoğrafındaki QR/kod.
- **QR kodu yeniden üretme**: Kayıtlı koddan taranabilir QR kod gösterir. Başka bir iPhone'da Ev uygulamasıyla doğrudan taranabilir.
- QR içeriğinden kurulum kodu, kategori ve kurulum kimliği (setup ID) otomatik çözülür. Matter QR'ından manuel eşleştirme kodu hesaplanır.
- Oda bazlı gruplama, favoriler, arama, not alanı, listelerden ve detaydan tek dokunuşla kopyalama.
- JSON yedekleme / geri yükleme (birleştirerek; aynı kayıtta daha yeni olan korunur).

## Envanter ve gizlilik

- Ana Sayfa kodu eksik cihazları, çakışan seri numaralarını, yaklaşan bakım ve garantileri gösterir. Apple Ev’den gelen erişim durumu ve pil, son içe aktarma veya yenileme sırasındaki bilgilerdir.
- Cihazlar sekmesinde kart ve liste arasında geçiş yapın. Cihaz sayfasındaki **Görsel bul** ile internetten kopyaladığınız ya da kendi çektiğiniz görseli ekleyin; arka plan cihazda silinir. Arama sitesine yalnızca ekranda görünen marka ve model yazısı gider. Detay → Envanter → Düzenle ile fatura fotoğrafı ekleyin. Fiş toplamının ürün bedeliyle eşleştiğini kontrol edin. Harcamalar para birimi bazında ayrı tutulur.
- Tara sekmesi en fazla 20 fotoğrafı sırayla işler. Her fotoğrafta tek etiket kullanın. Aynı model önerilerini doğrulamadan kaydetmeyin.
- Ayarlar → Son Silinenler bölümünde 30 gün içinde geri yükleme yapılabilir. Süresi dolan kayıtlar uygulama etkinleştiğinde temizlenir. Önceki dışa aktarımlar değişmez.
- PDF raporunda kurulum kodu alanı ve ekler bulunmaz. Cihaz adları ve oda bilgileri paylaşılacağı için dosyayı göndermeden önce kontrol edin.
- Ayarlar → Otomatik yedek isteğe bağlıdır. Seçilen klasöre, değişiklik olduğunda uygulama açıkken günde bir ayrı dosya yazılır. **Parola ile koru** açılırsa dosyalar şifrelenir ve parola yalnızca cihazın Anahtar Zinciri’nde tutulur. Parolasız dosyalarda kodlar açık durur. Dosyaları saklama süresini siz yönetirsiniz.
- iOS 26’da cam yüzeyler, iOS 18 ve üstünde yakınlaşma geçişleri kullanılır. Hareketi Azalt özel animasyonları sınırlar.

## Gereksinimler

- Mac + Xcode 26 veya üstü
- iOS 17+ iPhone (canlı tarama için A12 Bionic veya daha yeni)
- Ücretsiz Apple ID yeterli

## Kendi iPhone'una kurulum (ücretsiz Apple ID)

1. Depoyu klonlayın ve `HomePass.xcodeproj` dosyasını Xcode ile açın.
2. Xcode > Settings > Accounts bölümünden Apple ID'nizi ekleyin.
3. Proje > **HomePass** hedefi > **Signing & Capabilities**:
   - *Team*: "Kişisel Ad (Personal Team)" seçin.
   - *Bundle Identifier*: benzersiz bir değer yapın, ör. `com.adiniz.homepass`.
4. iPhone'u kabloyla bağlayın, hedef olarak seçin ve ▶︎ ile çalıştırın.
5. iPhone'da Ayarlar > Genel > VPN ve Aygıt Yönetimi bölümünden geliştiriciye güvenin. Gerekirse Ayarlar > Gizlilik ve Güvenlik > **Geliştirici Modu**'nu açın.

> **Not:** Ücretsiz hesapla imzalanan uygulamalar **7 günde bir** sona erer. Verileriniz silinmez; Xcode'dan yeniden çalıştırmanız yeterlidir. Yine de düzenli olarak **Ayarlar > Yedeği dışa aktar** ile yedek alın.

## Yedekleme (ücretsiz)

Uygulamada **Ayarlar → Yedek oluştur** seçeneğini kullanın. Dosyayı şifrelemek isterseniz **Parolalı yedek oluştur**’u seçip en az 10 karakterlik parolayı güvenli bir yere kaydedin. Bu parola saklanmaz ve sıfırlanamaz. Açılan Dosyalar penceresinden:

- **iCloud Drive** → otomatik olarak Apple hesabınıza yüklenir.
- **Google Drive** → iPhone'da Google Drive uygulaması yüklüyse Dosyalar'da konum olarak görünür (Dosyalar > ••• > Düzenle ile etkinleştirin).

Geri yüklemek için **Yedekten geri yükle** ile aynı dosyayı seçin.

## İleride: iCloud otomatik senkronizasyon (ücretli Apple Developer hesabı)

CloudKit yalnızca ücretli hesaplarda kullanılabilir. Hesabınız olduğunda:

1. **Signing & Capabilities** > **+ Capability** > **iCloud** ekleyin, *CloudKit*'i işaretleyin ve `iCloud.com.mylifer.homekitpass` kapsayıcısını oluşturun. Farklı bir ad seçerseniz `HomePass/Services/Persistence.swift` içindeki `cloudKitContainerID` değerini de güncelleyin.
2. **+ Capability** > **Background Modes** > *Remote notifications* işaretleyin.
3. Build Settings > **Active Compilation Conditions** değerine `CLOUDKIT_SYNC` ekleyin (Debug ve Release).

Mevcut yerel veriler ilk açılışta iCloud'a yüklenir. Model, CloudKit kurallarına göre (tüm alanlar varsayılan değerli, benzersizlik kısıtı yok) tasarlandı.

## Proje yapısı

```
HomePass/
  App/HomePassApp.swift          Uygulama girişi
  Models/                         SwiftData modeli, kategori, form taslağı
  Services/
    SetupCode.swift               HomeKit (X-HM) / Matter (MT:) çözümleyici, biçimlendirici, Verhoeff
    Persistence.swift             SwiftData + isteğe bağlı CloudKit
    BackupService.swift           JSON yedekleme / geri yükleme
    QRCodeGenerator.swift         QR üretimi (CoreImage)
    ImageCodeReader.swift         Fotoğraftan QR / metin okuma (Vision)
  Views/                          SwiftUI ekranları
```

Proje Xcode 16'nın klasör senkronizasyonunu kullanır; `HomePass/` klasörüne eklenen dosyalar otomatik olarak projeye dahil olur.

## Kod biçimleri hakkında

- **HomeKit QR**: `X-HM://` + 9 karakter base36 (kurulum kodu, bayraklar, kategori) + 4 karakter kurulum kimliği. Uygulama kurulum kimliği bilinen her HomeKit kodu için QR'ı yeniden üretebilir. Kimlik yoksa yalnızca 8 haneli kod gösterilir; Ev uygulamasında "Kodu elle gir" ile kullanılabilir.
- **Matter QR**: `MT:` + base38. Kayıtlı QR içeriği aynen gösterilir; ayrıca 11 haneli manuel kod hesaplanır.

## Ürün bilgileri ve gizlilik

Matter QR kodlarındaki ve 21 haneli geçerli manuel kodlardaki VID/PID çifti, [CSA Distributed Compliance Ledger](https://on.dcl.csa-iot.org/) kayıtlarının uygulamaya dahil edilen kopyasında aranır. Tarama sırasında bir sunucuya veri gönderilmez. Üretici için vendorName, ürün adı için productName, model için varsa partNumber kullanılır. Ürün adını ve diğer alanları kaydetmeden önce düzeltebilirsiniz. Önceki kayıtlar için düzenleme ekranındaki katalog satırına dokunarak boş alanları tamamlayabilirsiniz.

HomeKit QR kodundan kategori ve kurulum kimliği okunabilir. Sekiz haneli HomeKit veya 11 haneli Matter kodu tek başına ürün eşleştirmeye yetmez. Matter QR kodunda isteğe bağlı seri numarası varsa okunur. **Düzenle → Seri numarasını tara** ile S/N yazısını veya barkodu kameradan, fotoğraftan ya da kayıtlı ekten okuyun. Etiketteki seri numarasıyla karşılaştırıp seçin ve kaydedin. İşlem cihazda gerçekleşir. Kurulum koduyla karışabilen 8, 11 ve 21 haneli etiketsiz sayılar için S/N yazısını da gösterin. **Seri numarası eksik** filtresiyle kalan kayıtları bulun. Parolasız yedekte fotoğraflar ve kodlar açık olarak saklanır.

Kataloğu güncellemek için depo kökünde `python3 Scripts/matter_catalog.py` çalıştırın. macOS üzerinde `bash Scripts/check-products.sh` ile örnek taramaları ve eski yedeklerin uyumluluğunu doğrulayın.

## Apple Ev ile kullanım

- **+ → Apple Ev’den aktar** ile izin verin. Birden fazla ev ve odada arama yapabilirsiniz. Seçilen cihazlar Pinhane’ye eklenir. Uygulama Apple Ev’e yazmaz. Ev erişimi yalnızca bu özelliği açtığınızda istenir.
- Mevcut bir kayıtta **Düzenle → Apple Ev ile eşleştir** seçeneği boş bilgileri tamamlar. Apple Ev eşleştirme kodlarını sağlamaz. Seri numarası için yalnızca iOS’un sunduğu aksesuar bilgileri kontrol edilir. Apple iOS 11’den beri bu alanı desteklemiyor. Boş kalırsa QR ile birlikte S/N yazısını veya seri numarası etiketli barkodu gösterin. **Kodu eksik** filtresinden etiket ekleyin veya **+ → Kod tara** ile cihazı seçin.
- **Bağlı kayıtları güncelle** arama sonucunda görünen bağlı cihazların ad ve oda bilgilerini onayınızla yeniler. Kendi verdiğiniz isimler değişebilir. Kodlar ve notlar korunur. Apple Ev’den silinen cihazların Pinhane kayıtları kalır.
- Cihazda çalıştırmak için Apple Developer hesabındaki ilgili uygulama kimliğinde HomeKit yeteneği ve uygun profil gerekir. Manuel TestFlight iş akışı gerektiğinde yalnızca bu kimlikte HomeKit yeteneğini etkinleştirip yeni profil ister. API yetkisi yetersizse hesap yöneticisi bu yeteneği etkinleştirmelidir. İmzalanan sürümü dahili gruba eklemeden önce Apple’ın şifreleme sorularını kullanılan sürüme göre değerlendirin.

## Gizlilik ve kurtarma

Uygulama kilidi isteğe bağlıdır. Cihaz parolası veya biyometriyle açılır. Uygulama değiştirici önizlemesi gizlenir. Pano içeriği yereldir ve bir dakika sonra sona erer. Uygulama kilidi yerel veritabanını bağımsız bir parola ile şifrelemez.

Parolalı JSON yedekleri sürüm 1 biçiminde, rastgele 16 bayt tuz, PBKDF2-HMAC-SHA256 (600.000 tur) ve AES-256-GCM kullanır. Yedekler ev adlarını, bağlantı kimliklerini, fotoğrafları ve kodları içerir. Eski düz JSON yedekleri okunabilir. Yeni yedekler için güncel uygulamayı kullanın.

### Ürün bilgilerini tamamlama

Kamerada QR algılandığında uygulama ürün bilgilerini ve etiketteki yazıları birlikte değerlendirmeye çalışır. Sadece rakam algılanırsa sayısal kodu kullanmak için onay verin. Model ve üretici için etiketin yazılı kısmını da gösterin. Eski kayıtların detayında mevcut QR veya modelden belirlenebilen bilgiler gösterilir. Değişiklikleri kalıcı yapmak için Düzenle → Kaydet yolunu izleyin.

Ürün adı cihazın evdeki adından ayrı tutulur. Kamera veya fotoğraf okumasında “Model:”, “Manufacturer:”, “S/N:” gibi alanlar aranır. Etiket ve katalog sonuçlarını kaydetmeden kontrol edin. Belirsiz modellerde katalogdan elle seçim yapabilirsiniz. Katalog CSA kayıtlarına ek olarak örnek Tapo L930 etiketinin model eşleşmesini içerir.

### HomeKit cihazını yerel ağda bulma

HomeKit QR taramasından sonra formda **HomeKit QR ile yerel ağda ara** seçeneğini açabilirsiniz. Bu tercih sonraki taramalar için saklanır. Uygulama altı saniye boyunca Bonjour üzerinden _hap._tcp duyurularını dinler. Kurulum kimliği ve duyurulan cihaz kimliğinden hesaplanan SHA-512 özetinin ilk dört baytı duyurudaki sh ile karşılaştırılır. Kurulum kodu gönderilmez. Kısa özet yalnızca bir ipucudur. Tek eşleşmede modeli ve varsa üreticinin ek seri alanını doğrulayarak boş alanları doldurun. Standart duyuruda seri numarası yoktur. Ağ kimliği seri numarası olarak kullanılmaz. Matter veya köprü arkasındaki alt cihazlar için bu yöntem kullanılmaz.

Alternatif olarak **Düzenle → Seri numarası tara veya ekran görüntüsü seç → Fotoğraftan** yolundan Apple Ev ya da üretici uygulamasında seri numarası açıkça görünen bir ekran görüntüsünü seçin. Önerilen değeri doğrulayın. Bu işlem görüntüyü kayda eklemez.
