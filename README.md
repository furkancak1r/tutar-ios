# Tutar

Tutar; aylık bütçe planlama, günlük gelir gider takibi, harcama analizi ve kredi kartı taksitlerini yönetmek için geliştirilmiş, tamamen ücretsiz ve açık kaynak bir iPhone/iPad bütçe uygulamasıdır. Reklam, analitik, izleyici, hesap, satın alma, abonelik, bağış veya paywall içermez.

> English documentation follows the Turkish section.

## Özellikler

- Yazarken kuruşları otomatik kaydıran hızlı numaratör; istenirse ondalık giriş
- Not ve kategori önerileriyle hızlı gelir/gider kaydı
- Haftalık, aylık ve yıllık analiz; arama ve kategori kırılımları
- Ay özetini sağa/sola kaydırarak veya oklarla ay değiştirme
- Günlük, haftalık, aylık ve yıllık genel/kategori bütçeleri
- Gelir/Gider görünümünde düzenlenebilir, sıralanabilir kategoriler ve tek dokunuşla eklenen öneriler
- Tek sefer, tekrar veya taksit seçeneklerini aynı **Plan** menüsünden ayarlama
- Toplam tutarı kuruşu kuruşuna koruyan bağlı taksit planları
- Her taksitte sıra göstergesi (`1/3`, `2/3`, `3/3`)
- Tek taksiti veya seçili taksit ve sonrasını düzenleme/silme
- Gelecek taksitleri geçmiş işlemlerden ayrı gösterme
- Altın, gümüş ve döviz birikimlerini Ayarlar’daki para birimine canlı çapraz kur veya manuel fiyatla dönüştürerek izleme
- Dime/Tutar CSV içe aktarma, işlem CSV dışa aktarma ve tam JSON yedekleme/geri yükleme
- Türkçe ve İngilizce; Sistem / Türkçe / English dil seçimi
- Tüm ISO para birimleri; Türkçede varsayılan TRY ve seçimi koruyan yerel biçimlendirme
- Düz siyah-beyaz vurgu sistemi; gradient içermeyen açık/koyu görünüm
- Koyu/açık mod, Dynamic Type, VoiceOver etiketleri ve iPhone/iPad düzenleri
- Yerel Core Data saklama ve isteğe bağlı özel iCloud/CloudKit eşzamanlama
- İsteğe bağlı aygıt kilidi, yerelleştirilmiş widget ve günlük yerel hatırlatıcı

Taksitler ayrı bir sekme değildir. Yeni veya mevcut bir işlemin **Plan** alanında, “Tek sefer” ve “Tekrar” seçeneklerinin yanında ayarlanır; oluşan taksitler ait oldukları aylardaki normal işlem listesinde görünür.

### Yedekte ay dönemi

Tam JSON yedeğinde `periodSettings` alanı ay dönemini saklar. Örneğin `{"mode":1,"cutoffDay":20,"overrides":{"2026-11":18}}` için dönem normalde ayın 20’sinde, Kasım 2026’da ise 18’inde biter. `mode: 0` takvim ayını kullanır. Tam yedeği geri yüklemek bu ayarları da değiştirir. Alan yoksa mevcut ayarlar korunur. İşlem CSV’si ay dönemi ayarlarını içermez.

## Kısayollar ve Siri

Kısayollar’da Tutar’ı arayın. **Tutar tam yedeğini dışa aktar** eylemi JSON yedeği, **Tutar işlemlerini CSV olarak dışa aktar** eylemi CSV dosyası verir. Sonraki adım olarak **Dosyayı Kaydet** ekleyip güvendiğiniz bir klasör seçin. Tam yedek finansal verilerinizi içerir.

**Tutar son işlemi getir** eylemi, işlem tarihine bakmadan en son eklenen kaydı JSON dizisi olarak verir. **Bu tarihten sonra eklenenler** alanına tarih girerseniz o andan sonra eklenen tüm kayıtları en yeniden başlayarak alırsınız. Sonuç yoksa `[]` döner. Her kayıtta `id`, `date`, `createdAt`, `note`, `amount`, `income`, `categoryName` ve `categoryEmoji` bulunur.

E-posta için Tutar kapandığında eylemi çalıştırın. İlk kaydın `id` değerini son gönderdiğiniz kimlikle karşılaştırın. Kayıt varsa ve kimlik farklıysa e-postayı gönderip kimliği kaydedin. Birden fazla kayıt ekliyorsanız tarih filtresini kullanın.

Düzenli yedek için Kısayollar → Otomasyon’da günün bir saatini veya Tutar’ın kapanmasını seçin. iOS her yeni işlem kaydı için otomasyon tetikleyicisi sunmaz. Cihazın kilidini açmanız gerekebilir. Uygulama Kilidi açıksa her dışa aktarımda kimlik doğrulaması gerekir. Siri’ye “Tutar yedeğini al” diyerek de başlatabilirsiniz.

## Kurulum ve geliştirme

Gereksinimler: macOS, Xcode 26 veya daha yeni sürüm ve [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
git clone https://github.com/furkancak1r/tutar-ios.git
cd tutar-ios
xcodegen generate
open Tutar.xcodeproj
```

Simülatör derlemesi ve testler:

```sh
xcodebuild build -project Tutar.xcodeproj -scheme Tutar \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO

xcodebuild test -project Tutar.xcodeproj -scheme Tutar \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO
```

### Zorunlu UI renk kuralları

- `AccentColor` yalnız ön plan/navigation vurgusudur; düğme, swipe action veya başka bir etkileşimli dolgu olamaz.
- Düzenleme satıra dokunarak yapılır; tüm silme swipe eylemleri açık ve koyu modda denetlenen `tutarDeleteSwipeAction` üzerinden geçer. Doğrudan `.swipeActions` kullanımı yasaktır.
- Sabit siyah/beyaz kontrol dolguları ve `.borderedProminent` yasaktır. Dinamik sistem renkleri kullanılmalı; yeni kontroller açık/koyu kontrast UI testinden geçmelidir.

Bu kurallar her push ve pull request'te çalışır. Yerelde aynı kontrol:

```sh
sh scripts/check-ui-colors.sh
```

Kendi cihazınızda çalıştırmak için bundle ID, App Group, iCloud container ve geliştirme takımını kendi Apple Developer hesabınızla değiştirin.

CloudKit development şemasını oluşturmak için Debug çalıştırmasına `-initialize-cloudkit-schema` argümanını bir kez ekleyin; TestFlight veya App Store dağıtımından önce CloudKit Console’daki şema değişikliklerini production’a dağıtın.

## Kaynak, atıf ve lisans

Tutar, [Dime](https://github.com/rafsoh/dimeApp) temel alınarak oluşturulmuş değiştirilmiş bir çalışmadır. Dime’ın özgün yaratıcısı Rafael Soh’tur; önceki katkılar Git geçmişinde kendi yazarlarıyla korunmaktadır. Bu türev ilk kez **4 Ağustos 2026** tarihinde Tutar olarak değiştirilmiştir ve dayandığı upstream revizyonu `0463cb8caba237de781ae02e70a2ec82ae900c67`’dir.

Kaynak geçmişi yeniden yazılmamıştır. `upstream` uzaktaki özgün projeyi, `origin` ise bu açık kaynak türevi gösterir. Ayrıntılı bildirimler için [NOTICE.md](NOTICE.md) dosyasına bakın.

Tutar ve tüm türev kod GNU General Public License v3.0 altında yayımlanır. Tam metin [LICENSE](LICENSE) dosyasındadır. Önceki katkıların telif hakları kendi sahiplerinde, 2026 Tutar değişikliklerinin telif hakkı Furkan Çakır’dadır. Bu yazılım hiçbir garanti olmadan sunulur.

## Gizlilik ve destek

- [Gizlilik politikası](https://furkancak1r.github.io/tutar-ios/privacy.html)
- [Destek](https://furkancak1r.github.io/tutar-ios/support.html)
- E-posta: [furkancakr7@gmail.com](mailto:furkancakr7@gmail.com)

---

## English

**Get latest Tutar transaction** returns a JSON array ordered by creation time, newest first. Leave **Added after** blank for the latest entry or set it to return all entries created strictly after that time. No matches returns `[]`. Check the entry’s `id` before sending an email to avoid duplicates.

Full JSON backups include `periodSettings`. For example, `{"mode":1,"cutoffDay":20,"overrides":{"2026-11":18}}` ends each period on the 20th except November 2026, which ends on the 18th. Mode 0 uses calendar months. Restoring a backup replaces these settings only if the field is present. Transaction CSV files do not include period settings.

In Shortcuts, search for Tutar and choose **Export Tutar full backup** (JSON) or **Export Tutar transactions as CSV**. Add **Save File** and choose a trusted folder. Run it on a schedule or when Tutar closes. iOS has no trigger for each new transaction. You may need to unlock your device, and App Lock requires authentication for each export. You can also ask Siri to “Back up Tutar”.

Tutar is a completely free and open-source iPhone/iPad app for tracking everyday income, expenses, and card installments. It contains no advertising, analytics, tracking, account system, purchases, subscriptions, donations, or paywalls.

The automatic-cents keypad makes amount entry immediate, with an optional decimal mode. Past-entry suggestions, separate expense/income category lists with one-tap suggested categories, swipeable months, search, weekly/monthly/yearly analysis, all ISO currencies, and general or category budgets cover everyday tracking. Dime/Tutar CSV import, transaction CSV export, and a complete JSON backup provide local data portability. The interface uses a flat monochrome accent system with no gradients.

Installments are configured inside the transaction **Schedule** menu beside One time and Repeat, not in a separate tab. The flow creates exactly the selected number of linked transactions, assigns any rounding remainder to the final installment, shows positions such as `1/3`, and supports editing or deleting one installment or the selected installment and all following ones. Future installments are shown separately and count toward spending only in their own calendar month.

Tutar supports complete Turkish and English localization, locale-aware dates and money, Dynamic Type, VoiceOver, dark mode, iPhone/iPad layouts, local Core Data storage, optional private iCloud/CloudKit sync, optional device authentication, a localized widget, and local reminders.

The Savings tab tracks gold, silver, and CBRT-supported currencies in the currency selected in Settings. Automatic cross rates use CBRT and a keyless precious-metal quote service with cached and manual-price fallbacks; holdings never create transactions or change budgets and analysis.

Tutar is a modified work based on [Dime](https://github.com/rafsoh/dimeApp), originally created by Rafael Soh with contributions preserved in Git history. It was first modified as Tutar on **4 August 2026**, based on upstream revision `0463cb8caba237de781ae02e70a2ec82ae900c67`. The complete source is available in this repository and remains licensed under GNU GPLv3; see [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).

Support and privacy pages are linked above. Build instructions are identical to the Turkish section. Initialize the development CloudKit schema once with the `-initialize-cloudkit-schema` Debug launch argument, then deploy the schema changes to production in CloudKit Console before TestFlight or App Store distribution.
