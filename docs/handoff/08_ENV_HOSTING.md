# بيئة التطوير والتشغيل والاستضافة

لا توجد أي كلمة مرور أو مفتاح سري في هذا الملف ولا في المستودع. الأسرار في ملف .⁨env⁩ المحلي وفي إعدادات ⁨Render⁩ فقط.

## بيئة التطوير عند هاشم

- النظام: ⁨Windows⁩ مع ⁨WSL2⁩ (⁨Ubuntu⁩)، و ⁨Docker Desktop⁩ مع تكامل ⁨WSL⁩، و ⁨uv⁩ مع ⁨Python 3.12⁩، و ⁨Cursor⁩ متصل بـ ⁨WSL⁩.
- نسخة الخادم: داخل ⁨WSL⁩ في المسار ⁨`~/NutriGuideAI`⁩ (هنا يُشغَّل الخادم وقاعدة البيانات).
- نسخة التطبيق: في ⁨Windows⁩ في المسار ⁨`C:\dev\NutriGuideAI`⁩ (هنا يُبنى ⁨Flutter⁩ وملف ⁨APK⁩).
- إطار ⁨Flutter⁩ 3.47.7 مع ⁨Android Studio⁩ والمحاكي.
- مفتاح توقيع التطبيق: ⁨`C:\dev\keys\nutriguide-release.jks`⁩ مع ملف كلمات المرور بجانبه، خارج المستودع دائمًا. فقدانه يعني أن النسخ الجديدة لا تُثبَّت فوق القديمة؛ احتفظ بنسخة احتياطية منه في مكان آمن.
- ملفات ⁨APK⁩ المبنية: ⁨`C:\dev\NutriGuideAI_builds\`⁩
- ملاحظة ⁨Git⁩: مفتاح ⁨SSH⁩ داخل ⁨WSL⁩ عليه عبارة مرور، فالدفع إما عبر ⁨Git⁩ في ⁨Windows⁩ بـ ⁨HTTPS⁩، أو بعد تفعيل ⁨keychain⁩ في ⁨WSL⁩.

## تشغيل الخادم محليًا (طرفية ⁨WSL⁩)

```bash
cd ~/NutriGuideAI
docker compose up -d db
cd backend
uv sync
uv run alembic upgrade head
uv run uvicorn app.api.main:app --host 0.0.0.0 --port 8000
```

للتحقق افتح في المتصفح:

```text
http://localhost:8000/api/v1/health
http://localhost:8000/api/docs
```

لإعادة بناء قاعدة التطوير من الكتالوج (يمسحها بالكامل، ويرفض أي قاعدة غير محلية):

```bash
cd ~/NutriGuideAI/backend
uv run python -m scripts.rebuild_dev_db --yes
```

## الاختبارات محليًا (مستهدفة فقط)

```bash
cd ~/NutriGuideAI/backend
uv run ruff check . && uv run mypy app
uv run pytest -q tests/services/test_adaptive.py
```

```powershell
cd C:\dev\NutriGuideAI\mobile
flutter analyze
flutter test test/features/plan
```

المجموعات الكاملة تُترك لـ ⁨GitHub Actions⁩ بعد الدفع.

## تشغيل التطبيق على المحاكي

- المحاكي يصل للخادم المحلي على العنوان 10.0.2.2:8000، وعند المشاكل يُستخدم ⁨adb reverse tcp:8000 tcp:8000⁩.
- الهاتف الحقيقي على الشبكة المحلية يحتاج عنوان الحاسوب و ⁨netsh portproxy⁩ بصلاحية المدير؛ الخطوات في ⁨mobile/docs/INSTALL_APK.md⁩.

## المساعد الذكي (⁨Gemini⁩)

- المفتاح مجاني من ⁨Google AI Studio⁩ باسم هاشم، ويوضع فقط في متغير البيئة ⁨GEMINI_API_KEY⁩ على الخادم، ولا يوضع في التطبيق أبدًا.
- النموذج الافتراضي للمحادثة والصور: ⁨gemini-3.1-flash-lite⁩ (زمن نحو 2 ثانية)، والاحتياطي ⁨gemini-3.5-flash⁩ عند أخطاء 404 و 503 و 504. النماذج الأخرى كانت غير متاحة أو بطيئة جدًا بهذا المفتاح (اختبار 2026-11-29).
- متغيرات أخرى: ⁨AI_ENABLED⁩ (يطفئ كل مسارات الذكاء الاصطناعي)، و ⁨OFF_CONTACT⁩ (بريد التواصل الذي يُرسل لـ ⁨Open Food Facts⁩)، وحدود الاستخدام اليومية. القائمة الكاملة في .⁨env.example⁩.

## الاستضافة الحالية على ⁨Render⁩

- الخادم منشور تجريبيًا على العنوان التالي (منذ 2026-11-03):

```text
https://nutriguideai-77dx.onrender.com/api/v1/health
```

- الاشتراك المجاني محجوز لشهر واحد عبر زميل الاستضافة، وقاعدة البيانات على ⁨Render⁩ أيضًا. القاعدة المجانية في ⁨Render⁩ لها صلاحية محدودة (نحو 30 يومًا)، وقد تنتهي في أوائل ديسمبر 2026: يجب أخذ نسخة احتياطية منها الآن (⁨pg_dump⁩) قبل أي شيء.
- الخطة المجانية تنام بعد 15 دقيقة بلا طلبات، والاستيقاظ نحو دقيقة، وبناء يوم واحد من الخطة بين 14 و 39 ثانية لضعف المعالج.
- النسخة المنشورة قديمة (ما قبل المساعد الذكي، الواجهة البرمجية 1.2.0 وستة ملفات ترحيل).

## ما يلزم لإعادة النشر الكاملة

1. دمج ⁨feature/smart-assistant⁩ في ⁨main⁩ بعد تجربة الهاتف.
2. نسخة احتياطية من قاعدة ⁨Render⁩.
3. تشغيل ملفات الترحيل الجديدة 0007 إلى 0010 على القاعدة (⁨alembic upgrade head⁩).
4. إضافة متغيرات البيئة الجديدة في ⁨Render: GEMINI_API_KEY⁩ و ⁨AI_ENABLED⁩ و ⁨OFF_CONTACT⁩.
5. تغيير فرع النشر إلى ⁨main⁩، والتحقق من /⁨api/v1/health⁩ (يجب أن يظهر الإصدار 1.3.0).
6. بناء ⁨APK⁩ جديد بعنوان ⁨Render⁩ على حاسوب هاشم (مفتاح التوقيع هناك):

```powershell
cd C:\dev\NutriGuideAI\mobile
flutter build apk --release --dart-define=API_BASE_URL=https://nutriguideai-77dx.onrender.com
```

- دليل الاستضافة الكامل لزميل الاستضافة: ⁨mobile/docs/HOSTING_HANDOFF.md⁩، لكنه كُتب قبل المساعد الذكي، ويحتاج تحديث عدد ملفات الترحيل والمتغيرات الجديدة والإصدار 1.3.0.
- بيئة الحاوية السحابية التي كان يعمل منها ⁨Claude⁩ لا تصل إلى ⁨onrender.com⁩، لذلك كان الفحص يتم من متصفح هاشم.

## تغييرات خادم مؤجلة للنشر القادم

- الألياف لمرضى السكري: الحد الأدنى ثابت 25 جرامًا (⁨reference_seed.yaml⁩) بينما الهدف العام 14 جرامًا لكل 1000 سعرة (⁨targets.py⁩)، فتظهر أرقام متعارضة. التوصية: جعل حد السكري نسبيًا.
