# دليل الإطلاق والنشر السحابي — ملوك المال (KOM)

يوضح هذا الدليل الخطوات النهائية لإعداد التوقيع، المتجر الداخلي (IAP)، وخط أنابيب النشر السحابي عبر `Codemagic` لنظامي **Android (Google Play)** و**iOS (App Store / TestFlight)** دون تخزين أي مفاتيح سرية داخل مستودع الكود.

---

## 1. إعداد قاعدة البيانات والتحقق السيرفري للشحن الداخلي (Supabase)

1. نفّذ ملف الترحيل الخاص بالمتجر:
   - `supabase/migrations/20261122_step4_3_iap_store.sql`
2. انشر دالة Edge Function للتحقق من الإيصالات عبر Supabase CLI:
   ```bash
   supabase functions deploy verify-iap-receipt --no-verify-jwt=false
   ```
3. أضف أسرار الدالة السيرفرية عبر لوحة Supabase أو CLI:
   - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`: ملف JSON لحساب خدمة Google Play المصرّح له بـ `androidpublisher`.
   - `ANDROID_PACKAGE_NAME`: القيمة `com.kom.kom`.
   - `APPLE_SHARED_SECRET`: مفتاح App-Specific Shared Secret من App Store Connect.
   - `IAP_ALLOW_SANDBOX_MOCK`: اجعله `"false"` في بيئة الإنتاج (يمكن تفعيله `"true"` مؤقتاً في بيئة التجربة `Staging` فقط).

---

## 2. معرفات المنتجات داخل Google Play Console وApp Store Connect

أضف المنتجات الاستهلاكية (Consumables) بنفس المعرّفات المطابقة لجدول `public.iap_products`:

| Product ID | Bullion | First-Purchase Bonus | Reference Tier |
| --- | --- | --- | --- |
| `kom_bullion_100` | 100 | +15 | \$0.99 |
| `kom_bullion_550` | 550 | +100 | \$4.99 |
| `kom_bullion_1200` | 1200 | +250 | \$9.99 |
| `kom_bullion_2600` | 2600 | +600 | \$19.99 |
| `kom_bullion_6800` | 6800 | +1800 | \$49.99 |

---

## 3. إعداد التوقيع المحلي والسحابي (Android & iOS)

### أندرويد (Android Upload Keystore)
1. أنشئ مفتاح التوقيع محلياً (لا تقم برفعه إلى Git إطلاقاً):
   ```bash
   keytool -genkey -v -keystore android/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias kom_upload
   ```
2. للتشغيل المحلي، انسخ `android/key.properties.example` إلى `android/key.properties` واملأ كلمات المرور.
3. في **Codemagic** داخل مجموعة المتغيرات `kom_android_signing` أضف:
   - `CM_KEYSTORE_BASE64`: ناتج تحويل ملف `.jks` إلى Base64.
   - `CM_KEYSTORE_PASSWORD`
   - `CM_KEY_PASSWORD`
   - `CM_KEY_ALIAS` = `kom_upload`
   - `GPLAY_SERVICE_ACCOUNT_CREDENTIALS`: بيانات حساب النشر في Google Play (تبقى النسخة كـ Draft في قناة Internal حتى المراجعة النهائية).

### آيفون (iOS App Store Connect)
1. تأكد من تسجيل Bundle Identifier: `com.kom.kom` في حساب Apple Developer.
2. اربط تكامل **KOM App Store Connect** داخل Codemagic (Issuer ID + Key ID + `.p8` Private Key).
3. أنشئ مجموعة المتغيرات `kom_supabase_prod` داخل Codemagic وأضف:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`
   - `CM_BUILD_NAME` = `1.0.0`

---

## 4. التحقق قبل الرفع والبناء السحابي

- محلياً:
  ```bash
  flutter analyze
  flutter test
  ```
- عند دفع وسم إصدار جديد مثل `v1.0.0` يعمل خطا الإنتاج في `codemagic.yaml`:
  - `kom-android-release` يبني ملف `.aab` مشوشاً وموقعاً مع خريطة الرموز ويرفعه إلى مسار Google Play Internal.
  - `kom-ios-release` يبني ملف `.ipa` مشوشاً وموقعاً ويرفعه إلى TestFlight للمراجعة.
