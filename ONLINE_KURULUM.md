# Last Shot Bar — Ücretsiz Online Kurulum Rehberi (`ONLINE_KURULUM.md`)

**Last Shot Bar**, arkadaşlarınla 0 TL maliyetle online oynayabilmek için **Firebase Realtime Database (Ücretsiz Spark Planı)** REST API'sini kullanır. Kredi kartı gerekmez, ek C++ eklentisi veya sunucu kiralaması yoktur.

---

## 1. Ücretsiz Firebase Projesi Aç (Spark Planı — 0 TL)

1. Tarayıcıdan **[Firebase Console](https://console.firebase.google.com)** adresine gir ve Google hesabınla giriş yap.
2. **"Create a project" / "Proje oluştur"** butonuna tıkla.
3. Projeye bir ad ver (ör. `last-shot-bar-online`).
4. Google Analytics sorulursa kapatabilirsin (gerekli değildir).
5. **"Create project"** diyerek tamamla. Spark (Ücretsiz) planı varsayılan olarak aktiftir.

---

## 2. Realtime Database Oluştur

1. Sol menüden **Build > Realtime Database** (Derle > Realtime Database) bölümünü aç.
2. **"Create Database"** (Veritabanı oluştur) butonuna bas.
3. **Konum (Location):** Türkiye'ye en yakın düşük gecikme için **`europe-west1` (Belçika)** seçeneğini öneriyoruz.
4. **Güvenlik modu:** İlk kurulumda **"Start in test mode"** (Test modunda başlat) seçip **"Enable"** (Etkinleştir) de.

---

## 3. Önerilen Güvenli Kurallar (Rules)

> **Not:** Test modu 30 gün sonra otomatik olarak erişimi kapatır. Arkadaşlarınla kesintisiz oynamak için **Realtime Database > Rules** sekmesine geçip aşağıdaki kuralları yapıştırarak **"Publish"** (Yayınla) butonuna bas.

Bu kurallar yalnızca **4 haneli oda kodlarını** (`1000`–`9999`) ve oyun içi bağlantı testi yolunu (`_ping`) açar, diğer tüm yolları kapatır:

```json
{
  "rules": {
    "rooms": {
      "_ping": {
        ".read": true,
        ".write": false
      },
      "$roomCode": {
        ".read": "$roomCode.matches(/^[0-9]{4}$/)",
        ".write": "$roomCode.matches(/^[0-9]{4}$/)"
      }
    }
  }
}
```

> **İpucu:** Kişisel verileri saklamıyoruz; odalar yalnızca takma ad, görünüm numarası ve geçici oyun durumunu içerir.

---

## 4. Database URL'sini Kopyala

1. **Realtime Database > Data** (Veri) sekmesinin en üstünde yer alan `https://...` adresini kopyala.
2. Örnek format:
   - `https://last-shot-bar-online-default-rtdb.europe-west1.firebasedatabase.app`
   - *(Sonunda `/` olsa da oyun otomatik temizler.)*

---

## 5. URL'yi Oyuna Ekle (İki Kolay Yol)

### Yol 1 — APK Yeniden Derlemeden (Oyun İçi Tek Seferlik)

Arkadaşlarınla anında test etmek için en hızlı yoldur:

1. Oyunu telefonda aç ve Ana Menü'den **`ONLİNE AYARLARI`** butonuna dokun.
2. Firebase Realtime Database URL'sini yapıştır (**`YAPIŞTIR`** butonuyla tek tıkta).
3. **`TEST ET`** butonuna basıp **"Bağlantı başarılı!"** mesajını gör.
4. **`KAYDET`** butonuna bas. URL cihazında (`user://online_config.json`) güvenle saklanır.
5. Artık **`ODA KUR (ONLİNE)`** veya **`ODAYA KATIL (ONLİNE)`** ile hemen oynayabilirsin!

### Yol 2 — GitHub Secret ile APK'ya Otomatik Gömme

Her yeni APK derlemesinde URL'nin uygulamaya otomatik eklenmesini istersen (URL GitHub koduna asla yazılmaz!):

1. GitHub reponda **Settings > Secrets and variables > Actions** yolunu aç.
2. **"New repository secret"** butonuna tıkla.
3. **Name:** `FIREBASE_DB_URL`
4. **Secret:** Kopyaladığın `https://...` Firebase Realtime Database URL'si.
5. Kaydedip yeni bir commit push'ladığında (veya **Actions > Build Android APK > Run workflow** çalıştırdığında) GitHub Actions bu adresi derleme sırasında `config/online_config.json` içine otomatik yazar.

*(Oyun içinde özel URL kaydedersen her zaman önceliklidir; **`ÖZEL URL SIFIRLA`** diyerek derleme içi URL'ye dönebilirsin.)*

---

## 6. Sık Karşılaşılan Hatalar

| Hata Mesajı | Nedeni ve Çözümü |
| --- | --- |
| **Erişim reddedildi (401/403)** | Firebase **Rules** sekmesinde test süresi dolmuş olabilir veya kurallar kapalıdır. Yukarıdaki 3. adımdaki kuralları yayınla. |
| **Veritabanı bulunamadı (404)** | Kopyaladığın URL yanlış olabilir (proje konsol linki değil, Realtime Database **Data** sekmesindeki `https://...firebasedatabase.app` adresi olmalı). |
| **Sunucuya ulaşılamadı** | İnternet bağlantını kontrol et, URL'nin `https://` ile başladığından emin ol. |
| **Oda bulunamadı** | Oda kodu 4 haneli olmalıdır ve Host odayı açık tutuyor olmalıdır. |

---

## Notlar (Ücretsiz Spark Planı Limitleri)

Firebase Spark ücretsiz planı günlük 100 eşzamanlı bağlantı ve ayda 10 GB indirme sunar. 2–6 kişilik küçük arkadaş grupları için yüzlerce maç boyunca tamamen ücretsizdir.
