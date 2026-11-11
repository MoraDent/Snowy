# Snowy

نموذج Flutter أولي لإدارة عيادة أسنان. الواجهة والبيانات في هذه المرحلة تجريبية فقط؛ لا تدخل بيانات مرضى حقيقية.

## التشغيل في VS Code

تم إعداد مجلد Flutter محلي داخل `.tooling/flutter-sdk`، يستخدم ملفات الـSDK المثبتة للقراءة فقط، ويحتفظ بالكاش والإعدادات داخل `.tooling`. افتح مجلد Snowy في VS Code واضغط `F5` واختر `Snowy (Windows)`.

الأوامر المعتادة من طرفية VS Code:

```powershell
.\.tooling\flutter-sdk\bin\flutter.bat pub get --offline
.\.tooling\flutter-sdk\bin\flutter.bat run -d windows
```

## محتوى النموذج

- واجهة عربية RTL متجاوبة.
- تنقل الرئيسية والمرضى.
- فتح ملف مريض تجريبي.
- لا يوجد تسجيل دخول أو تخزين دائم أو خدمة خلفية في هذه المرحلة.

## إعداد التطوير المحلي

- مجلد `.tooling` محلي وغير مضاف للمستودع؛ لا تنقله لجهاز آخر.
- يتضمن `.tooling/flutter-sdk` نسخة عمل تربط ملفات SDK الأصلية للقراءة، وتكتب ملفات القفل والكاش محليًا.
- إعداد حزمة Android `com.example.snowy_clinic` مؤقت، ويتطلب اعتماد معرّف رسمي قبل النشر.
- بيانات التطبيق في هذه المرحلة تدريبية، ولا تُدخل بيانات مرضى حقيقية.
- تشغيل Windows يحتاج Visual Studio مع حمل `Desktop development with C++`.
- تشغيل Android يحتاج Android SDK. لم يُكتشف Android SDK على الجهاز الحالي.

