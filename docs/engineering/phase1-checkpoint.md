# Phase 1 — Acceptance & Stability Checkpoint

26 نوفمبر 2026 · **قبول بصري ووظيفي نهائي لنطاق التدريب الحالي**. يظل DESIGN‑002 المرجع البصري الملزم. [سجل اعتماد المالك](decisions.md)

القبول يشمل الأجندة اليومية والأسبوعية وتجربة التدريب اللي اتراجعت على Windows وAndroid. [تقرير تسليم الواجهة](../agenda-v2/weekly/refinement/README.md) · [التحقق النهائي](../phase1-final/README.md) · [مراجعة الإغلاق الهندسي](../phase1-closure/README.md). أدلة الاختبارات والقياسات واللقطات الأصلية محفوظة.

[PERF-001](technical-debt.md) مفتوح واستثناء تغيير حجم النافذة مؤقت للتدريب فقط. اختبار Toshiba وفحص CVE وفحص تاريخ الأسرار وأدلة [بوابات الإنتاج وCloud Sync](../../SECURITY_RULES.md) باقين مفتوحين. حالة الاستخدام الإنتاجي تحتاج قرارًا مستقلًا وأدلة تحقق.

## تحسينات بصرية لاحقة

| الملاحظة | المتابعة عند اعتماد نطاق تحسين مناسب |
| --- | --- |
| بعض الكروت القصيرة أو المتزامنة تعرض وقت البداية أو مؤشر الحالة فقط | اختبر ترتيب المعلومات في المساحة الضيقة ووضوح الوصول للقائمة والتفاصيل مع الحفاظ على المدة والموضع الحقيقيين. |
| بعض تسميات الفلاتر والكروت بتتختصر على التابلت، وفي بيانات العرض الصناعية أسماء لاتينية في RTL | راجع الاقتطاع واتجاه النص ومقاس الخط في حالات العرض المدمج على Android وWindows. |
| اختلافات نسب الشريط الجانبي ومواقع بعض الأدوات والتسميات عن صورة DESIGN‑002 المركبة | استخدم مقارنة Windows وV2 لتحسين الاتساق البصري مستقبلًا. أظهر فقط المسارات والإجراءات المتاحة لنطاق التدريب، واحتفظ بمؤشرات حالات الجدولة الفعلية. |

الفروق دي محفوظة للتحسين، ومش طلب لتعديل الواجهة في نقطة الاستقرار. [دليل المقارنة المحلي](../phase1-final/README.md#حزمة-القبول-البصري).

## مراجعة Git والتوزيع

الفرع `refactor/clean-architecture` عند `4c885c4` وقت المراجعة. الـindex فاضي. كانت البداية 6 ملفات معدلة متتبعة و44 ملف غير متتبع. نقطة الاستقرار أضافت مستندين وعدلت سجل قرارات موجود أصلًا في الملفات غير المتتبعة. بصمة diff للتطبيق والاختبارات والتكوين الأصلي فضلت مطابقة للجولة السابقة.

- مفيش مسارات لقواعد بيانات أو APK أو مفاتيح توقيع أو SDK أو build أو إعدادات شخصية ضمن قائمة التغييرات المرشحة. `.tooling` و`build` وملفات Android المحلية المذكورة في قواعد التجاهل خارج القائمة. بعض المسارات التجريبية زي `.env` وقاعدة SQLite في جذر العمل مش محمية بقاعدة تجاهل عامة. اعتمد allowlist واضحة عند الـstaging بعد الموافقة.
- فحص أنماط أسرار محدود على نصوص المرشحين لم يطابق مفتاحًا أو token شائعًا. ما اتقرأتش قواعد المستخدم وما اتعرضتش قيم. اتراجعت لقطات Windows الـ28 من واجهة التطبيق ببيانات تدريب صناعية. اتفحصت PNGs الـ34 لمقاطع النص وEXIF ومفيش مقاطع من النوع ده.
- اتوجدت مؤشرات مسارات مستخدم Windows في 10 ملفات أدلة موجودة بالفعل في HEAD، بينها `docs/m2-2/restart-database-path.txt` وسجلات اختبارات أقدم. دي خارج الـCommits المقترحة. قبل Push عام، راجع محتوى النسخة الحالية والتاريخ واعتمد طريقة التعامل مع الأدلة الموجودة. تعديل أحدث Commit وحده ما يشيلش المحتوى من التاريخ. حالة ظهور المستودع للعموم لسه غير مؤكدة.
- احتفظ بالأدلة الخام والتتبّعات والنسخ الموقعة ومخرجات الجهاز داخل التخزين المحلي. ملف المعمارية المشترك في `05-documentation/Snowy/Architecture.md` خارج مستودع Snowy، ويحتاج مراجعة منفصلة لو له مستودع مالك.

## خطة الـCommits المحلية المعتمدة

القائمة التالية محددة بالملفات. وافق المالك على التنفيذ المحلي بعد مراجعة الإصدار المرشح. عند التنفيذ لاحقًا راجع فرق كل مجموعة، وأضف مساراتها الصريحة فقط، وافحص قائمة الـstaging والـdiff قبل كل Commit. أي تعديل محلي جديد خارج القائمة يفضل محفوظًا في الـworking tree.

### 1. `feat(scheduling): refine the Phase 1 weekly agenda`

- `lib/features/scheduling/daily_agenda.dart`
- `lib/features/scheduling/desktop_agenda_chrome.dart`
- `test/desktop_agenda_v2_test.dart`
- `test/weekly_equal_columns_test.dart`

### 2. `docs(phase1): record training verification evidence`

- `docs/agenda-v2/weekly/refinement/README.md`
- `docs/phase1-final/README.md`
- `docs/phase1-final/performance.json`
- `docs/phase1-closure/README.md`
- `docs/phase1-closure/windows-profile.json`

تحت **`docs/agenda-v2/weekly/refinement/windows/`** و**`docs/phase1-final/`**، الملفات الـ12 التالية في كل مجلد:

- `clinician-grants-en-1366x768.png`
- `details-ar-1366x768.png`
- `details-en-1366x768.png`
- `empty-ar-1366x768.png`
- `empty-en-1366x768.png`
- `single-doctor-en-1366x768.png`
- `weekly-ar-1024x768.png`
- `weekly-ar-1366x768.png`
- `weekly-ar-1920x1080.png`
- `weekly-en-1024x768.png`
- `weekly-en-1366x768.png`
- `weekly-en-1920x1080.png`

الملفات الإضافية التالية من **`docs/phase1-final/`**:

- `desktop-daily.png`
- `desktop-high-density-list.png`
- `desktop-high-density.png`
- `desktop-weekly-light.png`

**قبل إضافة أدلة النشر.** راجع العرض المنفصل لمستودع Snowy. حوّل الروابط للقطات Android والمقارنة وملف APK المحلي إلى ملاحظات توضح مكان الدليل المحلي بدون روابط تتطلب إدراج الحزم أو الصور المؤجلة. احتفظ بمحتوى القياسات ونتائج الاختبارات وملفات الأدلة الأصلية محليًا. الروابط إلى SnowyDesignStudio وملفات الـworkspace المشتركة مراجع لبيئة التطوير، ومش متوقع إنها تتحل في clone منفصل.

### 3. `docs(governance): record Phase 1 training acceptance`

- `.agents/skills/snowy-dev/references/verification.md`
- `AGENTS.md`
- `SECURITY_RULES.md`
- `docs/toolchain/README.md`
- `docs/engineering/decisions.md`
- `docs/engineering/performance.md`
- `docs/engineering/technical-debt.md`
- `docs/engineering/phase1-checkpoint.md`

### 4. `docs(planning): scope the shell and authentication foundation`

- `docs/engineering/shell-authentication-plan.md`

### أدلة محفوظة محليًا وخارج قائمة الـCommit

- `docs/agenda-v2/weekly/refinement/android/tablet-clinician-details.png`
- `docs/agenda-v2/weekly/refinement/android/tablet-landscape.png`
- `docs/agenda-v2/weekly/refinement/android/tablet-portrait.png`
- `docs/phase1-final/tablet-landscape.png`
- `docs/phase1-final/tablet-portrait.png`
- `docs/phase1-final/design-002-comparison.png`

لقطات التابلت ممكن تظهر شريط نظام الجهاز. صورة DESIGN‑002 المركبة تضم نسخة من المرجع المقفول. إدراج أي من المجموعة دي في توزيع عام يحتاج مراجعة محتوى أو إذن مشاركة المرجع حسب الحالة. تفضل الأدلة الأصلية متاحة محليًا للمراجعة. خطة الـCommits تضم **46 ملفًا** مشروطة بمراجعة الروابط وقرار النشر. الـindex ظل فاضي طوال المراجعة.

## نقطة التوقف

المالك اعتمد Phase 1 للتدريب. المطلوب في نقطة الاستقرار هو مراجعة قوائم الـCommits و[خطة Application Shell & Authentication Foundation](shell-authentication-plan.md). الموافقة دي للـCommits المحلية فقط. النشر الخارجي له مراجعة مستقلة، وتنفيذ المرحلة التالية يفضل خارج نقطة الاستقرار.
