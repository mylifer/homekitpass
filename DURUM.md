# Devir notu: Pinhane (homekitpass)

## Şu an (27 Aralık 2026)

- Varsayılan dal `claude/happy-feynman-xg607j`. Son sürüm 1.0 (17), bu notla aynı commit'ten
  TestFlight'a yüklenir; sonucu `testflight.yml` ve `internal-test.yml` çalışmalarında görünür.
- 17'de yeni: cihaz sayfasında **Görsel bul**. Marka ve modelle internette arama açılır, kopyalanan
  resim yapıştırılır, arka planı telefonda silinir. Kendi fotoğrafı ve kamera da kullanılabilir.
- Sekiz arayüz testi ve derleme, 17'nin uygulama kodunda geçti.

## Gerçek iPhone'da denenmedi

- Görsel bul: internetten kopyala-yapıştır, kamera, arka plan silme (gerçek bir ürün resmiyle
  yalnızca Mac'te denendi; simülatörde çalışmaz).
- Otomatik yedeğin klasöre yazılması ve hatırlatma bildiriminin gelmesi.

## Kullanıcının kararları

- Ana sayfa: beş örnekten 2 numara. Açılış animasyonu: 4 numara. Ad: Pinhane.
- Cihaz sayfasında kod, etiket görünümünde kalır; daha modern hali beğenilmedi.
- Yedek parolası isteğe bağlıdır.
- iCloud eşitleme beklemede: tek telefon kullanılıyor, gerek yok.

## Denenip işe yaramayanlar

- Ürün resmini tamamen kendiliğinden bulmak: Matter ürün listesinde resim alanı yok, güvenilir
  bir kaynak bulunamadı.
- Bütün arayüz testlerini tek makinede çalıştırmak: süre sınırına takılıyor. `serial-ui.yml`'yi
  `tests` girdisiyle iki üç testlik parçalarla başlat. "not acquired by Runner" ve hiç test
  başlamadan 40 dakikada düşme makine sorunudur, yeniden çalıştır.

## Sıradaki adım

- Kullanıcının 17'yi telefonda denemesini beklemek. Başka planlı iş yok.
- "Pinhane" adının marka tescili araştırılmadı.
