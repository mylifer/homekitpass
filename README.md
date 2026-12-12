# HomePass (kişisel)

HomeKit ve Matter cihazlarının kurulum kodlarını fiziksel kart/etiket yerine iPhone'da saklayan, **sunucusuz ve ücretsiz** bir iOS uygulaması.

- Supabase, Firebase vb. hiçbir arka uç yok; tüm veriler cihazda (SwiftData).
- İsteğe bağlı iCloud (CloudKit) senkronizasyonu hazır, tek bayrakla açılır.
- JSON yedeği iCloud Drive veya Google Drive'a Dosyalar uygulaması üzerinden kaydedilir.

## Özellikler

- **Kamera ile tarama** (VisionKit): `X-HM://` HomeKit QR kodları, `MT:` Matter QR kodları ve etiketteki 8 haneli (`123-45-678`) ya da Matter 11 haneli (`1234-567-8901`) metin kodları.
- **Fotoğraftan okuma**: ekran görüntüsü ya da etiket fotoğrafındaki QR/kod.
- **QR kodu yeniden üretme**: Kayıtlı koddan taranabilir QR kod gösterir. Başka bir iPhone'da Ev uygulamasıyla doğrudan taranabilir.
- QR içeriğinden kurulum kodu, kategori ve kurulum kimliği (setup ID) otomatik çözülür. Matter QR'ından manuel eşleştirme kodu hesaplanır.
- Oda bazlı gruplama, favoriler, arama, not alanı, tek dokunuşla kopyalama.
- JSON yedekleme / geri yükleme (birleştirerek; aynı kayıtta daha yeni olan korunur).

## Gereksinimler

- Mac + Xcode 16 veya üstü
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

Uygulamada **Ayarlar → Yedeği dışa aktar** deyin. Açılan Dosyalar penceresinden:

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

HomeKit QR kodundan kategori ve kurulum kimliği okunabilir. Sekiz haneli HomeKit veya 11 haneli Matter kodu tek başına ürün eşleştirmeye yetmez. Seri numarası yalnızca bunu ayrıca içeren desteklenen Matter QR kodlarından alınır. Fotoğraf ekleri ve kodlar dışa aktarılan JSON içinde şifrelenmez.

Kataloğu güncellemek için depo kökünde `python3 Scripts/matter_catalog.py` çalıştırın. macOS üzerinde `bash Scripts/check-products.sh` ile örnek taramaları ve eski yedeklerin uyumluluğunu doğrulayın.
