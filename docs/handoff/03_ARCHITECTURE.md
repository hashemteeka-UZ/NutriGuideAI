# البنية التقنية

## الصورة العامة

- تطبيق ⁨Flutter⁩ على الهاتف يعمل دون اتصال (⁨Offline-first⁩) بقاعدة محلية ⁨Drift⁩، ويتزامن مع الخادم عبر صندوق صادر (⁨Outbox⁩) ومسار تغييرات.
- خادم ⁨FastAPI⁩ بلغة ⁨Python⁩ 3.12 فوق ⁨PostgreSQL 16⁩، ومعه مُحسِّن ⁨CP-SAT⁩ من ⁨OR-Tools⁩ وطبقة تعلم آلة بـ ⁨numpy⁩ و ⁨scikit-learn⁩.
- المساعد الذكي يمر فقط عبر بوابة واحدة في الخادم تتصل بـ ⁨Gemini⁩، ولا يتصل الهاتف بـ ⁨Gemini⁩ مباشرة، ولا يخرج من الخادم إلا سياق مُصغّر ومُقرّب.

## هيكل المستودع

```text
backend/            FastAPI app, Alembic migrations, tests, scripts, catalog data
  app/api/          routers, schemas, errors, rate limiting (slowapi), planner limit
  app/services/     business logic (targets, planner, optimizer, plan_swap, adaptive,
                    cook_with, lessons, health_readings, products, vision, sync ...)
  app/ml/           features, LinUCB, rewards, replay, ML planning, tag classifier
  app/ai/           gateway.py (only Gemini caller), privacy.py, assistant/, prompts/
  app/pipeline/     catalog build pipeline (extract, lookup, gates, classify, load)
  app/db/           SQLAlchemy 2.0 models, session, types
  alembic/versions/ 0001 .. 0010
  data/catalog/     recipe batches + DATASET_MANIFEST.yaml (catalog v3)
  data/lessons/     lessons.yaml (8 draft lessons)
  data/knowledge/   assistant knowledge cards
  scripts/          rebuild_dev_db, export_openapi, measure_plan_latency, ml_simulate,
                    ml_tag_eval, planner_comparison_report, assistant_smoke, gemini_smoke
mobile/             Flutter app
  lib/app/          app, router (go_router), shell, smart_add, tab_swipe
  lib/core/         api client, db (Drift), sync, network, storage, theme, ui kit, l10n
  lib/features/     assistant auth catalog cook devices health lessons logging plan
                    products profile progress ramadan reference reminders report
                    server_check shopping today vision water weight
  docs/             HOSTING_HANDOFF.md, INSTALL_APK.md, advice_sources.md
docs/
  PROJECT_CONTEXT_v4_21.md   architecture reference (DB design and decisions up to API)
  api/openapi.json, API_GUIDE.md
  project/DEV_JOURNAL.md     journal J-001..J-067 (with sources)
  project/DEV_LOG_V2.md      smart assistant phases A..J
  project/report/            report sources and theory material
  reports/                   generated evaluation reports
.github/workflows/  ci.yml (backend + Postgres service), mobile.yml (flutter analyze + test)
docker-compose.yml  PostgreSQL 16 (db) + throwaway db_test
```

## الخادم (⁨Backend⁩)

- الطبقات: الموجّهات (⁨routers⁩) لا تحتوي منطقًا، وتستدعي الخدمات (⁨services⁩)، والخدمات تتعامل مع قاعدة البيانات عبر ⁨SQLAlchemy 2.0⁩.
- المكتبات الأساسية: ⁨FastAPI⁩، ⁨SQLAlchemy 2.0⁩، ⁨Alembic⁩، ⁨psycopg 3⁩، ⁨OR-Tools⁩، ⁨numpy⁩، ⁨scikit-learn⁩، ⁨pwdlib⁩ مع ⁨Argon2⁩، ⁨PyJWT⁩، ⁨slowapi⁩، ⁨google-genai⁩، ⁨rank-bm25⁩، ⁨Pillow⁩.
- المصادقة: كلمات المرور مُجزّأة بـ ⁨Argon2id⁩، ورمز وصول ⁨JWT⁩ قصير مع رمز تحديث (⁨Refresh Token⁩) يُدوَّر ويُخزَّن في الجدول ⁨refresh_tokens⁩.
- الحماية: تحديد معدل الطلبات لكل عنوان، وحد لطلبات المُخطِّط المتزامنة (يرجع ⁨503 PLANNER_BUSY⁩)، ورموز أخطاء موحّدة، و ⁨CORS⁩ من الإعدادات، والمفاتيح السرية في متغيرات البيئة فقط.
- العقد (⁨Contract⁩): ⁨OpenAPI⁩ بالإصدار 1.3.0، وعدد العمليات 59، ويُولَّد عميل ⁨Dart⁩ للتطبيق من الملف ⁨docs/api/openapi.json⁩.

## قاعدة البيانات

- قاعدة ⁨PostgreSQL 16⁩، و 45 جدولًا، و 10 ملفات ترحيل (⁨Migrations⁩)، و 104 قيود ⁨CHECK⁩ و 60 مفتاحًا أجنبيًا تختبرها اختبارات التكامل على قاعدة حقيقية.
- ثلاثة نطاقات: المرجع (الأطعمة والمغذيات من ⁨USDA⁩، الفئات، المطابخ، مسببات الحساسية، الحالات الصحية وحدودها)، والكتالوج (الوجبات ومكوناتها وقيمها وخطواتها)، والمستخدم (الحساب، الملف الصحي، الأهداف، الخطط، السجلات، الوزن، الماء، التفاعلات، القراءات، الدروس).
- ملفات الترحيل بالترتيب: 0001 البنية الأولى، 0002 قيد خانة الوجبة في الخطة، 0003 الرموز والمتغيرات، 0004 قيود المكونات، 0005 أوقات الاستيقاظ والنوم وتفضيلات الوجبات وخطوات التحضير، 0006 حذف الحالات الملغاة، 0007 المساعد الذكي (القراءات، ذاكرة المنتجات، استهلاك الذكاء الاصطناعي، النشاط اليومي، عناصر الطبق)، 0008 تقييم المساعد، 0009 السعرات المتكيفة ووضع رمضان، 0010 الدروس اليومية.
- قاعدة ثابتة: لا تغيير للبنية إلا بملف ترحيل جديد، و«متطلبات البيانات تحدد البنية وليس العكس».

## التطبيق (⁨Mobile⁩)

- إطار ⁨Flutter 3.47.7⁩، وإدارة الحالة ⁨Riverpod 3⁩، والتنقل ⁨go_router⁩، والشبكة ⁨dio⁩، والقاعدة المحلية ⁨Drift⁩ (الإصدار 11 من مخطط القاعدة) مع تشفير ⁨sqlite3mc⁩، والرموز في ⁨flutter_secure_storage⁩.
- مكتبات الميزات: ⁨health⁩ (⁨Health Connect⁩)، ⁨workmanager⁩، ⁨mobile_scanner⁩، ⁨image_picker⁩، ⁨record⁩ (الصوت)، ⁨pdf⁩، ⁨flutter_local_notifications⁩، ⁨animations⁩.
- البنية: مجلد لكل ميزة (⁨feature-first⁩) داخله طبقات البيانات والحالة والواجهة، واختبار معماري يمنع الاستيرادات الخاطئة بين الطبقات.
- المزامنة: كل كتابة تذهب إلى صندوق صادر بمفاتيح عدم تكرار (⁨Idempotency⁩)، ثم دفعة إلى /⁨api/v1/sync/batch⁩، وتُسحب التغييرات من /⁨api/v1/sync/changes⁩.
- الإصدار الرسمي يرفض أي خادم بلا https، ويُمرَّر عنوان الخادم عند البناء بـ --⁨dart-define⁩=⁨API_BASE_URL⁩.

## الاختبارات والتكامل المستمر

- الخادم: ⁨ruff⁩ و ⁨mypy⁩ و ⁨pytest⁩، مع اختبارات تكامل على ⁨PostgreSQL⁩ حقيقية، وأكثر من 1,600 اختبار في آخر عدّ كامل معروف.
- التطبيق: ⁨flutter analyze⁩ و ⁨flutter test⁩، و 925 اختبارًا ناجحًا بعد جولة تحسين التجربة.
- خدمة ⁨GitHub Actions⁩ تشغّل المجموعتين كاملتين عند كل دفع (⁨ci.yml⁩ و ⁨mobile.yml⁩)، والمستودع عام فالتشغيل مجاني.
- قاعدة السرعة: أثناء التطوير تُشغَّل الاختبارات المستهدفة فقط، والمجموعة الكاملة تُترك لـ ⁨GitHub Actions⁩.

## أهم الوثائق التفصيلية في المستودع

- معمارية قاعدة البيانات والقرارات حتى الواجهة البرمجية: ⁨docs/PROJECT_CONTEXT_v4_21.md⁩
- دليل الواجهة البرمجية: ⁨docs/api/API_GUIDE.md⁩
- سجل مراحل المساعد الذكي: ⁨docs/project/DEV_LOG_V2.md⁩
- يوميات التطوير بالمصادر: ⁨docs/project/DEV_JOURNAL.md⁩
