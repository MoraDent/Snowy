# Snowy M3.1 — UX & Visual Refinement

26 نوفمبر 2026 · القبول البصري معلق

## اللي اتغير

- اختيار الموظف ببطاقات قابلة لإعادة الاستخدام فيها اسم صناعي ودور وأفاتار. البطاقات بتتوزع حسب العرض والمنصة وحجم الخط. كتالوج الملفات يصلح لإضافة البحث عند زيادة العدد، والقائمة الحالية فيها ثلاثة ملفات كحد أقصى.
- شاشة الفرع بتعرض اسم المؤسسة والفرع، وتوضح الاختيار قبل التأكيد الصريح. نطاق التدريب والعزل بين الفروع فضلوا على القواعد الحالية.
- شاشة الجلسة بتعرض الموظف ودوره والفرع ووقت البداية بلغة Snowy وتفضيل الساعة على الجهاز. Session UUID موجود داخل الجلسة ومخفي من الواجهة العادية. التبديل والإنهاء ليهم إجراءات واضحة، والانتقال المباشر إلى Application Workspace متسجل كهدف M3.4.
- شاشة التعليق بتحجب الشاشة اليومية والحوارات. من شاشة الجلسة المعلقة ينفع تبديل الموظف أو إنهاء الجلسة. لو مسار يومي أو حوار مفتوح، لازم استئناف نفس الملف والرجوع من المسار الأول عشان حواجز المسودات والعمليات المعلقة تفضل شغالة. مهلة الخمول 10 دقائق، والأسطح المحمية والمنح الحساسة تفضل مقفولة.

## التحقق والأدلة

| الفحص | النتيجة |
| --- | --- |
| Flutter Analyze | نجح بلا ملاحظات. |
| Full Test Suite | 259 اختبار ناجح، منهم اختبارات Phase 1. اتغطى إخفاء الـUUID، بداية الجلسة، إنهاء وتبديل الجلسة وهي معلقة، حجب الحوارات، والتفاف البطاقات وعمل Tab وEnter في عرض 360px. |
| Windows | بناء Debug x64 وتشغيل `main.dart` نجحا. اللقطات من Snowy على Windows بقاعدة تدريب مؤقتة، عند 1366×768 و1024×768 وDPR 1.0. التعليق في التسجيل اتفعّل بإشارة دورة حياة داخل تشغيل المراجعة. |
| Android | بناء Debug ARMv7 نجح باستخدام Gradle المحلي Offline، وتحديث حزمة التدريب على Samsung SM‑T585 احتفظ ببياناتها. اتأكد فعليًا الاختيار واللمس وتبديل اللغة والوضع والتعليق عند مغادرة التطبيق، والتبديل والإنهاء من شاشة التعليق، وحجبهم أثناء وجود مسار يومي مفتوح لحين الاستئناف والرجوع. |
| إمكانية الوصول | اختبارات Flutter راجعت اسم الموظف والدور في شجرة الإتاحة، والتركيز والتنقّل والاختيار بالكيبورد. اتقرت أسماء عناصر التطبيق من شجرة الإتاحة على التابلت. تفعيل TalkBack نقل الجهاز لشاشة نظام، فمراجعة النطق داخل Snowy تظل مفتوحة. الإعدادات الأصلية للتابلت اتراجعت بعد إعادتها. استعلام Windows UI Automation ما قدرش يثبت أسماء العناصر في النافذة العادية. |

| اللقطات | الحالات |
| --- | --- |
| Windows · English Dark | [الفرع](refinement-evidence/win-en-dark-branch.png) · [الموظفون](refinement-evidence/win-en-dark-profiles.png) · [جلسة نشطة](refinement-evidence/win-en-dark-active.png) · [تعليق](refinement-evidence/win-en-dark-paused.png) · [بعد التبديل](refinement-evidence/win-en-dark-switched.png) |
| Windows · عربي Light | [الفرع](refinement-evidence/win-ar-light-branch.png) · [الموظفون](refinement-evidence/win-ar-light-profiles.png) · [جلسة نشطة](refinement-evidence/win-ar-light-active.png) · [تعليق](refinement-evidence/win-ar-light-paused.png) |
| Android · عربي Dark | [الفرع](refinement-evidence/android-ar-dark-branch.png) · [الموظفون](refinement-evidence/android-ar-dark-profiles.png) · [جلسة نشطة](refinement-evidence/android-ar-dark-active.png) · [تعليق](refinement-evidence/android-ar-dark-paused.png) |
| Android · English Light | [الموظفون](refinement-evidence/android-en-light-profiles.png) · [جلسة نشطة](refinement-evidence/android-en-light-active.png) · [بعد الإنهاء](refinement-evidence/android-en-light-ended.png) |

## الخط العربي

صور Snowy بتوضح فرق شكل العربي بين المنصتين. الثيم يطلب Tahoma في العرض العريض بالعربي. Tahoma موجود على Windows، والتابلت فيه خطوط Noto Naskh Arabic وNoto Naskh Arabic UI بدل عائلة Tahoma. الخط الفعلي لكل محرف يعتمد على fallback النظام. احتفظنا بإعدادات الخط الحالية لحين اعتماد الاختيار.

[مقارنة فعلية للعائلات الثلاث في Edge](refinement-evidence/arabic-type-comparison.png) بنفس النص العربي في Light وDark، وبأحجام 27 و18 و15px. اتأكد تحميل الأوزان الستة من المتصفح. حجم المصدر بالجدول هو حجم TTF المنشور للأوزان المقارنة أو الملف المتغير الكامل. عرض العينة بقياس المتصفح عند 18px ووزن 400 لعبارة «مؤسسة التدريب · الفرع المحلي».

| الخط | حجم المصدر | عرض العينة | الملاحظة |
| --- | ---: | ---: | --- |
| IBM Plex Sans Arabic | 480,540 بايت · Regular وSemiBold | 211px | أقصر عرض للعينة، وتفاصيل النص الصغير واضحة في المعاينة. الاختيار المقترح للمراجعة في Snowy. |
| Tajawal | 120,352 بايت · Regular وBold | 225px | أخف ملفات في المقارنة، والعينة بتحتاج مساحة أفقية أكبر. |
| Noto Sans Arabic | 844,676 بايت · ملف متغير | 220px | مرونة في الأوزان والعرض، ومساحة رأسية أكبر في المعاينة. |

العائلات الثلاث منشورة بترخيص SIL OFL 1.1. حجم الملفات مرجع للتغليف. أداء Flutter وحجم حزمة التطبيق يحتاجوا قياس فعلي بعد اختيار الخط. المعاينة استخدمت خطوط الويب في المتصفح، وحزمة Snowy ما فيهاش ملفات خطوط أو اعتماديات جديدة. [IBM Plex](https://github.com/google/fonts/blob/main/ofl/ibmplexsansarabic/OFL.txt) · [Tajawal](https://github.com/google/fonts/blob/main/ofl/tajawal/OFL.txt) · [Noto Sans Arabic](https://github.com/google/fonts/blob/main/ofl/notosansarabic/OFL.txt)

## الملفات والقرارات المفتوحة

- [training_startup.dart](../../../lib/features/training/training_startup.dart) لشاشات الفرع والملفات والجلسة. [training_startup_cubit.dart](../../../lib/features/training/cubit/training_startup_cubit.dart) لوقت البداية والإنهاء من الجلسة المعلقة. [m31_training_startup_test.dart](../../../test/m31_training_startup_test.dart) للتحقق من المسار والإتاحة.
- [m3-architecture.md](../m3-architecture.md) لتسجيل هدف Application Workspace في M3.4. [المراجعة السابقة](review.md) تحتفظ بأدلة M3.1 الأصلية.
- القرار المطلوب هو قبول الواجهات واختيار الخط. اختبار النطق بقارئ الشاشة على الجهاز وقياس خط معتمد في Flutter ما زالا مفتوحين. DESIGN-001 وDESIGN-002 وStandard Renderer والـSchema وقواعد العمليات محفوظة. لا تغييرات في M3.2 أو M3.3 أو HEAD.

