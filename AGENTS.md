# Pinhane (homekitpass)

HomeKit ve Matter kurulum kodlarını iPhone'da saklayan, sunucusuz iOS uygulaması (SwiftUI,
SwiftData). Uygulamanın adı **Pinhane**; proje klasörü ve Xcode projesi hâlâ `HomePass`.
Özellikler, yapı ve gizlilik ayrıntıları: `README.md`.

## Kullanıcıyla çalışma biçimi

- Kullanıcının kodlama eğitimi yok. Sade Türkçe ve kısa yaz: ne oldu, neden oldu, ne değişti.

## Kurallar

- Ad Pinhane oldu ama uygulama kimliği (bundle identifier), proje adı ve yedek biçimi **bilerek**
  değiştirilmedi. Değiştirilirse eski veriler ve yedekler kopar.
- Kurulum kodları cihazdan çıkmaz; arka uç eklenmez. Eski yedekler okunabilir kalmalı.
- Commit başlıkları İngilizcedir.

## Yayın

- `Build` her gönderide çalışır. TestFlight yüklemesi elle başlatılan `testflight.yml` iş akışıyla
  yapılır ve daha önce kullanılmamış, artan bir derleme numarası ister.

## Devir teslim (bütün yapay zekâ araçları için)

Bu projede farklı zamanlarda farklı araçlar çalışır (Claude, Codex, Antigravity).
Ortak hafıza sohbetler değil, bu depodur.

- **Başlarken:** depoyu güncelle, `DURUM.md`'yi ve son commit'leri oku. Not kodla
  çelişirse koda güven ve notu düzelt.
- **İş bitince ya da yarım kalınca**, son yanıttan önce `DURUM.md`'yi güncelle: şu anki
  durum, yarım kalanlar, denenip işe yaramayanlar, kullanıcının kararları ve nedenleri,
  sıradaki adım. Kullanıcıdan hatırlatma ya da onay bekleme.
- `DURUM.md` değişiklik listesi değildir, onu git tutar. En üstte güncel durum durur;
  eskiyen ayrıntı kısaltılır ya da silinir (git geçmişinde kalır).
- Kalıcı kurallar `DURUM.md`'ye değil bu dosyaya yazılır.
- Not, kodla aynı commit'te gider. Yalnızca not değiştiyse başlığa `[skip ci]` yazılır.
- Depo **herkese açık**: şifre, anahtar, gerçek kişisel veri (ad, e-posta, konum, tutar) yazılmaz.
- `.devir/denetle.sh` bunu kendiliğinden denetler: kod değişip not güncellenmediyse
  işi bitirmeden seni bir kez geri gönderir. Kaldırma, devre dışı bırakma.
