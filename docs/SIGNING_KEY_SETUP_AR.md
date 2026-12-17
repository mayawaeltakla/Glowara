# إعداد مفتاح التوقيع الجديد (قرار مايا: مفتاح جديد، والمعرّف `com.glowara.app` يبقى)

هذه الخطوات **تنفّذينها أنتِ**. لا ترسلي لي المفتاح ولا كلمات المرور أبدًا، ولا تضعيها في أي ملف داخل المستودع.

> الأثر: النسخة الموقّعة بالمفتاح القديم المكشوف **لا يُثبَّت فوقها** الإصدار الجديد. تُصدَّر البيانات أولًا (الإعدادات ← تصدير ملف)، ثم يُحذف القديم ويُثبَّت الجديد وتُستورد البيانات.

## 1) أنشئي المفتاح على حاسوبك (فيه Java/keytool)
```
keytool -genkeypair -v -keystore glowara-release-2.jks -alias glowara -keyalg RSA -keysize 4096 -validity 10000
```
اختاري كلمة مرور قوية (تُسأَلين عنها في الطرفية، لا تُكتب في أمر). احفظي الملف وكلمة المرور في **مدير كلمات مرور أو خزنة خارج GitHub** ونسخة احتياطية ثانية. **فقدان المفتاح يعني ألا تستطيعي تحديث التطبيق أبدًا.** لا تضعي الملف في المستودع.

## 2) جهّزي القيم
- نص المفتاح: `base64 -w0 glowara-release-2.jks` (على ماك: `base64 -i glowara-release-2.jks`).
- البصمة: `keytool -list -v -keystore glowara-release-2.jks -alias glowara` وانسخي سطر SHA256.

## 3) ضعي الأسرار في GitHub
المستودع ← Settings ← Environments ← أنشئي/افتحي `production-release` ← **Environment secrets**:

| الاسم | القيمة |
|---|---|
| `GLOWARA_KEYSTORE_B64` | ناتج base64 |
| `GLOWARA_STORE_PASSWORD` | كلمة مرور المخزن |
| `GLOWARA_KEY_PASSWORD` | كلمة مرور المفتاح |
| `GLOWARA_KEY_ALIAS` | `glowara` |
| `GLOWARA_EXPECTED_SHA256` | بصمة SHA256 (اختياري لكنه مفيد) |

وفي نفس البيئة فعّلي **Required reviewers** وأضيفي نفسك.

## 4) قبل أي إصدار
- فعّلي Secret scanning وPush protection (Settings ← Code security).
- فعّلي Branch protection على `main`.
- جرّبي نسخة التجربة (artifact من بناء `main`) على هاتفك.

## 5) الإصدار الرسمي (لا يُشغَّل إلا بأمرك)
Actions ← «Release Glowara» ← Run workflow ← اكتبي `PUBLISH` ووسمًا جديدًا غير `latest`. راجعي البصمة المطبوعة في السجل وقارنيها ببصمتك.

## 6) بعدها
حذف إصدار `latest` القديم (فيه APK بالمفتاح المكشوف) بعد أن تتأكد كل من ثبّتته من نقل بياناتها.

**ما لم يُجرَّب:** مسار الإصدار الرسمي لم يُشغَّل قط لأن الأسرار لم تكن موجودة.
