# M3.2 — قياسات أولية لخيارات KDF وحماية المفاتيح

## قياسات فعلية

الأرقام تقيس عينات صناعية فقط. على جهاز Windows التطوير استخدمنا OpenSSL 3.5.9 الموجود بالفعل، بعيّنة تهيئة ثم 7 عمليات مستقلة بكل إعداد وsalt عشوائي للقياس، مع إهمال المخرجات السرية في الاختبار. زمن Windows يتضمن إنشاء عملية CLI. على Samsung SM‑T585 / API 27 / ARMv7 فقسنا داخل مزود JCA المثبت على الجهاز، بخمس عينات بعد التهيئة، في برنامج اختبار مؤقت خارج حزمة Snowy. لا يوجد مُتحقق PIN في التشغيل العادي.

| الجهاز ومزود القياس | الإعداد المقارن | وسيط ms | أقصى عينة ms |
| --- | --- | ---: | ---: |
| Windows / OpenSSL | Argon2id ‏19 MiB وt=2 وp=1 | 78.70 | 94.47 |
| Windows / OpenSSL | Argon2id ‏64 MiB وt=3 و4 lanes بعامل تنفيذ واحد | 218.23 | 296.72 |
| Windows / OpenSSL | scrypt ‏N=2^17 وr=8 وp=1 | 403.63 | 441.49 |
| Windows / OpenSSL | PBKDF2-HMAC-SHA256 ‏600,000 دورة | 474.34 | 475.89 |
| SM‑T585 / Android JCA BC | PBKDF2-HMAC-SHA256 ‏600,000 دورة | 11,810.55 | 11,834.81 |

CLI المثبتة ما أتاحتش thread pool لأربع threads، فتم قياس إعداد 64 MiB على عامل تنفيذ واحد. المقارنة مرجع لاختيار عينة اختبار، والقياس مختلف بين OpenSSL وJCA ومن غير قياس تكافؤ مزودين أو وقت API حماية المفاتيح. الـSM‑T585 لم يتوفر فيه Argon2id مُثبت للاختبار. جهاز Toshiba المرجعي لم يُختبر. ما فيش اعتماد لمعلمات إنتاجية من النتائج دي. [عينات Windows](foundation-evidence/kdf-windows.json) · [OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html) · [RFC 9106](https://www.rfc-editor.org/rfc/rfc9106.html)

Windows DPAPI بنطاق CurrentUser نجح في round trip صناعي في الذاكرة. على Android 8.1 واجهة KeyInfo تدعم فحص وجود المفتاح في العتاد، لكن دعم العتاد لجهاز Snowy ومفتاح التطبيق ونسخ حالة العداد لسه يحتاج تجربة بهوية التطبيق. دعم StrongBox لا يمتد تلقائيًا إلى API 27. [DPAPI](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata) · [Android KeyInfo](https://developer.android.com/reference/android/security/keystore/KeyInfo) · [Android Keystore](https://developer.android.com/privacy-and-security/keystore)

**التوصية** قياس Argon2id في عيّنة مُدققة واحدة على Toshiba والتابلت قبل اختيار معاملات. افتح موافقة لقياس libsodium أو OpenSSL في تنفيذ مرجعي مستقل متوافق مع ARMv7 / API 27، مع قياس p50 وp95 وpeak RSS والحدود وقت التوازي. خلي تنفيذ PBKDF2 عبر مزود BC ده خارج الاختيار الافتراضي للتابلت بسبب زمن العينة. اختيار مزود KDF، وربط حماية المفاتيح، والعداد الدائم أو أي Schema محتاج قرار مستقل بعد القياس. [تصميم السلطة](verification-authority.md) · [Performance Budgets](../performance.md)

