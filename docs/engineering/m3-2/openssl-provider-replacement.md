# M3.2 — نتيجة مراجعة OpenSSL كبديل لمزوّد PIN

27 نوفمبر 2026 · Windows x64 · التدريب

**حالة البوابة: معلقة.** OpenSSL 3.5.9 هو آخر إصدار مستقر منشور وقت الفحص. فشل في مراجعة تنظيف ذاكرة Argon2id بعد خطأ داخلي. إصدار 3.5.10 هو المرشح التالي عند نشره والتحقق من حزمة المصدر وتوقيعها. استبعاد [libargon2 20190702](pin-provider-security-gate.md) يظل ساريًا. [صفحة تنزيل OpenSSL](https://openssl-library.org/source/) · [تنبيه 24 نوفمبر 2026](https://openssl-library.org/news/secadv/20261124.txt)

## الإصدار وسلسلة التوريد

- صفحة التنزيل الرسمية تعرض 3.5.9 الصادر في 29 سبتمبر 2026. في 27 نوفمبر، طلب release API وأرشيف 3.5.10 الرسمي ردّا بـHTTP 404، وGit لم يعرض الوسم المطلوب. التنبيه يحدد 1 ديسمبر 2026 موعدًا مقررًا للنشر. وثائق الثغرات فيها إصلاحات موصى بها في 3.5.10 عبر QUIC وDANE ومسارات X.509/PEM. القابلية للتأثر بهذه التنبيهات تتوقف على مكونات الحزمة والمسارات المستخدمة. سبب الرفض الخاص بـArgon2id موضح أدناه. [تنبيهات سلسلة 3.5](https://openssl-library.org/news/vulnerabilities-3.5/)
- وسم Git لـ3.5.9 يشير إلى commit ‏`45e844fa2a14ec92d146bd8f5778ac130b6625fb`. الترخيص في المصدر Apache 2.0. ملف المراجعة من ذلك الـcommit له SHA-256 ‏`6329A15AECE4EA626FF69F1CB58EC8BBE16787E466DF7F8329016C64DE98406F`. بصمة الملف تثبت محتوى نسخة المراجعة فقط. توقيع الإصدار المرشح وبصمة أرشيفه واعتماديات حزمة Windows معلقة لحد توفر الإصدار. [ترخيص المصدر](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/LICENSE.txt)

## نتائج المراجعة الثابتة

| المسار | النتيجة في 3.5.9 |
| --- | --- |
| تخصيص مساحة Argon2id | فشل التخصيص الرئيسي يبلّغ عن الخطأ ويرجع من `initialize`. نجاحه يحجز 64 MiB بالإعداد المعتمد. [التخصيص](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/providers/implementations/kdfs/argon2.c#L720-L746) |
| نجاح الاشتقاق | `finalize` يمسح البيانات الوسيطة الظاهرة في هذا المسار ويستدعي `OPENSSL_secure_clear_free` لمساحة Argon2id. [مسار النجاح](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/providers/implementations/kdfs/argon2.c#L750-L781) |
| فشل تجهيز الخيوط أو تشغيلها | `fill_mem_blocks_mt` قد يرجع خطأ بعد حجز المساحة، و`kdf_argon2_derive` يرجع قبل `finalize`. تحرير أو إعادة ضبط سياق KDF يمسح نسخ المدخلات الظاهرة في المصدر لكنه يفقد المؤشر من غير تحرير مساحة الاشتقاق. ده يترك احتمال احتجاز الذاكرة وبقاء محتواها داخل العملية. [أخطاء الخيوط](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/providers/implementations/kdfs/argon2.c#L556-L621) · [الرجوع المبكر](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/providers/implementations/kdfs/argon2.c#L1097-L1112) · [تحرير السياق](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/providers/implementations/kdfs/argon2.c#L981-L1009) · [إعادة الضبط](https://github.com/openssl/openssl/blob/45e844fa2a14ec92d146bd8f5778ac130b6625fb/providers/implementations/kdfs/argon2.c#L1114-L1145) |

اللقطة المقروءة من فرع الصيانة `openssl-3.5` عند `91eb1fad90a7bd30e452224bfb33d3a578e6acbc` تضيف مسح وتحرير مساحة Argon2id عند رجوع خطأ من ملء الذاكرة. بصمة SHA-256 لملف المراجعة `7C2E42A5CCA5721328C66A245EC1A412011977CDD27EC52639C77A4ABBE9DC53`. النتيجة تخص الكود المقروء من الفرع. فحص سلوك الخيوط على الفشل، بقاء البيانات وقياس الذاكرة فعليًا تظل مطلوبة على الحزمة المستقرة. [التنظيف في فرع الصيانة](https://github.com/openssl/openssl/blob/91eb1fad90a7bd30e452224bfb33d3a578e6acbc/providers/implementations/kdfs/argon2.c#L1106-L1119)

## الاختبارات والأداء

هذه مراجعة للمصدر والإتاحة. لا نتائج تشغيل جديدة لـKAT أو المدخلات المعدلة أو حقن الأخطاء أو التكرار والتزامن أو قياس التسرب. اتوقف بناء المزود قبل الدمج. نجاح RFC 9106 بمرجع 3.5.9 في التجربة السابقة دليل على المتجه المختبر في مسار النجاح. لا توجد نتائج Flutter Analyze أو Full Test Suite أو Windows Build & Run أو لقطات جديدة لشريحة PIN، لأن البوابة أوقفت تعديل التطبيق. [أدلة التجربة السابقة](argon2-trial.md)

| مؤشر Windows | libargon2 في التجربة السابقة | إصدار OpenSSL التالي |
| --- | ---: | --- |
| اشتقاق 64 MiB، وسيط / p95 | 58.65 / 66.56 ms | معلق |
| وسيط زمن CPU / قمة Working Set | 203.13 ms / 68,736 KiB | معلق |
| Flutter Profile على Worker، p95 لفجوة نبضة الواجهة / زمن الإطار | 9.04 / 4.60 ms | معلق |
| حجم DLL / زيادة ZIP التجريبية | 156,160 / 82,421 بايت | معلق |

## استئناف التحقق

- عند نشر إصدار مستقر فيه الإصلاح، تحقق من بصمة الأرشيف وتوقيع الناشر ومفتاح التوقيع الرسمي، وراجع فرق Argon2id والتنبيهات الرسمية. قيّم بناء Windows x64 يربط `libcrypto` فقط ويحصر استدعاءاته في المسار المطلوب. افحص واردات حزمة التوزيع وطريقة تحميل المكونات من موقع موثوق، وثبّت المصدر والبصمات في سجل البناء والتحديثات. مسار التحقق النهائي عبر EVP_KDF داخل Worker بطابور محدود. مدخلات PIN تبقى خارج وسائط سطر الأوامر ومتغيرات البيئة.
- احتفظ بالإعداد المعتمد كما هو: Argon2id v0x13، و65536 KiB، و3 دورات، و4 lanes، وملح عشوائي فريد 16 بايت، وخرج 32 بايت. راجع `threads` كإعداد تنفيذ مستقل و`lanes` كجزء من ناتج الخوارزمية. قارن نواتج KAT مع الدليل السابق وغطِّ مسارات الخطأ الآمنة في بيئة معزولة قبل قياس Profile/Release. [توثيق EVP_KDF Argon2](https://docs.openssl.org/3.5/man7/EVP_KDF-ARGON2/)
- بعد اجتياز البوابات، الموافقة الحالية تسمح باستكمال التحقق التدريبي والسلطة المستقلة وDPAPI من غير موافقة إضافية لمجرد تغيير المزود. Samsung SM-T585 وAndroid Keystore وToshiba وExternal Rollback Protection وSecure Recovery للإنتاج وProduction Security Acceptance تظل بوابات مفتوحة. [تصميم سلطة التحقق](verification-authority.md)
