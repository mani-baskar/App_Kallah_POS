# KALLAH POS — Folder & File Structure முழு விளக்கம் (தமிழ்)

> **Repository:** https://github.com/mani-baskar/App_Kallah_POS  
> **Branch:** `v1.0.1`  
> **ஆரம்ப ஆவணத்தின் code snapshot:** `dfe2c3d` (19 நவம்பர் 2026)
> **Folder structure புதுப்பிப்பு:** 21 நவம்பர் 2026; GitHub `v1.0.1` direct 15-module layout.  
> **ஆவண நாள்:** 19 நவம்பர் 2026  
> **ஆவணத்தின் நோக்கம்:** எந்த folder எதற்காக உள்ளது, அதற்குள் எந்த files உள்ளன, அவை ஒன்றுடன் ஒன்று எப்படித் தொடர்புபடுகின்றன, தற்போது எது செயல்படுகிறது / எது இன்னும் காலியாக உள்ளது என்பதை எளிதாக அறிய.

## 1. நம்முடைய project எதற்காக?

**KALLAH POS** என்பது **Flutter + Dart** மூலம் Android mobile மற்றும் Windows desktop-க்காக உருவாகும் **local-first POS app**.

- **Local-first:** எதிர்கால Sales, Purchase போன்ற வேலைகளை internet இல்லாமலும் செய்யும் வகையில் வடிவமைக்க வேண்டும். **ஆனால் அந்த SQLite business workflows தற்போது implement செய்யப்படவில்லை.**
- **Reuse first:** ஒரே header, navigation, theme, JSON loader, data provider போன்ற common code-ஐ மீண்டும் மீண்டும் எழுதக்கூடாது.
- **Approval first:** owner approval இல்லாமல் existing file/folder-ஐ rename, delete, move, புதிய structure உருவாக்கக் கூடாது. `.ai/AGENT_RULES.md` முக்கிய கட்டுப்பாட்டு ஆவணம்.
- **2026-11-21 நிலை:** Flutter app shell, 15 business module folders, 8 themes, Dashboard JSON UI, encrypted SQLCipher SQLite மற்றும் SystemSync code உள்ளது. முழுமையான billing/purchase workflows இன்னும் தனியாக develop செய்ய வேண்டியவை. இந்த ஆவணத்தின் பிற சில விவரங்கள் 19 நவம்பர் ஆரம்ப snapshot-ஐ விளக்குபவை.

## 2. Current `lib/features/` structure — 21 நவம்பர் 2026

இந்த 15 folders மட்டுமே business modules. `home/` மற்றும் `people/` ஏற்கெனவே இருந்த navigation-hub placeholders; அவை 15 business modules-ல் சேராது. பழைய `features/modules/` wrapper-உம், பயன்பாடில்லாத `features/more/` placeholder-உம் நீக்கப்பட்டன.

```text
App_Kallah_POS/
├── .ai/
│   ├── AGENT_RULES.md
│   └── PROJECT_CONTEXT.md
├── lib/
│   ├── main.dart
│   ├── app.dart                   # Common shell, More action, navigation, theme
│   ├── activation/               # Existing activation files
│   ├── core/
│   │   ├── common/               # AppDataProvider, JSON loader, shared helpers
│   │   ├── database/
│   │   │   ├── app_database.dart  # Single SQLCipher DB entrypoint
│   │   │   ├── database_tables.dart
│   │   │   └── Data Inject/
│   │   │       └── Modules/      # 15 JSON metadata assets; NOT Dart features
│   │   └── system_sync/
│   ├── features/
│   │   ├── administration/
│   │   │   ├── .gitkeep
│   │   │   ├── data_import_page.dart
│   │   │   └── data_import_service.dart
│   │   ├── assets/.gitkeep
│   │   ├── branches/.gitkeep
│   │   ├── cash/.gitkeep
│   │   ├── customers/.gitkeep
│   │   ├── dashboard/
│   │   │   ├── .gitkeep
│   │   │   └── dashboard_page.dart
│   │   ├── employees/.gitkeep
│   │   ├── expenses/.gitkeep
│   │   ├── inventory/
│   │   │   ├── .gitkeep
│   │   │   ├── inventory_page.dart
│   │   │   ├── inventory_overview_page.dart
│   │   │   ├── inventory_products_page.dart
│   │   │   ├── inventory_categories_units_page.dart
│   │   │   ├── inventory_stock_balance_page.dart
│   │   │   ├── inventory_count_adjustment_page.dart
│   │   │   ├── inventory_stock_ledger_page.dart
│   │   │   ├── inventory_reorder_alerts_page.dart
│   │   │   └── inventory_service.dart
│   │   ├── orders/.gitkeep
│   │   ├── purchase/.gitkeep
│   │   ├── reports/.gitkeep
│   │   ├── returns/.gitkeep
│   │   ├── sales/.gitkeep
│   │   ├── suppliers/.gitkeep
│   │   ├── home/.gitkeep         # Retained hub placeholder
│   │   └── people/.gitkeep       # Retained hub placeholder
│   ├── menu/                    # Existing menu styles; More remains in UI
│   ├── ui_kit/                  # Shared horizontal/vertical UI components
│   ├── Debug/
│   └── Secret Page/
├── test/
├── android/
├── windows/
├── assets/
├── docs/
└── pubspec.yaml
```

`more/` folder இல்லையென்றாலும் app-ன் **More button, Layout, About, Exit** அனைத்தும் அதேபோல் இயங்க வேண்டும். `lib/app.dart` மற்றும் `lib/menu/` இதை manage செய்கின்றன. `inventory/`, `sales/`-க்கு duplicate folder உருவாக்கப்படவில்லை.

## 3. Root folder — முதன்மையான config files

| File / Folder | ஏன் இருக்கிறது? | தற்போது என்ன உள்ளது? |
| --- | --- | --- |
| `lib/` | Dart application code அனைத்திற்குமான முக்கிய இடம் | UI, common data access, sample dashboard, database placeholders |
| `android/` | Android APK உருவாக்கும் native Gradle/Android project | AndroidManifest, Kotlin MainActivity, Gradle config, launcher resources |
| `windows/` | Windows desktop native Flutter build files வைக்கப் பயன்படுத்த வேண்டிய இடம் | தற்போது `.gitkeep` மட்டும்; native Windows runner சேர்க்கப்படவில்லை |
| `assets/` | App-க்கு சேர்க்கப்படும் படங்கள், branding போன்ற bundled resources | `Kallah Logo.png` |
| `test/` | Flutter widget/unit tests | `widget_test.dart` |
| `.ai/` | AI agents மற்றும் contributors பின்பற்ற வேண்டிய விதிகள் | `AGENT_RULES.md`, `PROJECT_CONTEXT.md` |
| `docs/` | Code மாற்றாமல் architecture/structure விளக்கங்கள் வைத்திருக்க | இந்தத் தமிழ் ஆவணம் |
| `pubspec.yaml` | Flutter dependencies, project name/version, asset registration | `sqflite_common`, `shared_preferences`, module JSON assets, logo ஆகிய declarations |
| `pubspec.lock` | Resolved package versions பதிவாகும் lock file | Git-ல் உள்ளது; dependency version consistency-க்காக |
| `analysis_options.yaml` | Dart static analysis / lint rules | Flutter lint configuration |
| `.gitignore` | Git-ல் commit செய்யக்கூடாத generated/local files | Ignore விதிகள் |
| `.metadata` | Flutter project metadata | Flutter உருவாக்கிய project தகவல்கள் |
| `README.md` | Repository-ன் ஆரம்ப அறிமுக file | தற்போது மிகச் சிறிய content; முழு structure விளக்கம் இந்த docs file-ல் |

### `android/`-ன் உள்ளமைப்பு

- `android/app/build.gradle.kts`: application ID, SDK/build configuration, Android app build.
- `android/app/src/main/AndroidManifest.xml`: launcher Activity போன்ற Android app declarations.
- `android/app/src/main/kotlin/com/example/app_kallah_pos/MainActivity.kt`: Flutter Android Activity entry.
- `android/app/src/main/res/`: Android launch background, launcher icons, themes.
- `android/app/src/debug/`, `profile/`: அந்த build modes-க்கான manifests.
- `android/build.gradle.kts`, `settings.gradle.kts`, `gradle.properties`, `gradle/wrapper/`: Gradle configuration.
- **தற்போதைய package ID** `com.example.app_kallah_pos`; production app ID/signing என்று எடுத்துக்கொள்ள வேண்டாம்.

## 4. `lib/` — App-ன் முக்கிய code

### `lib/main.dart` — App ஆரம்பிக்கும் இடம்

Flutter தொடங்கும்போது முதலில் `main()` இயங்கும்; பின்னர் `KallahApp`-ஐ launch செய்கிறது.

- Android-ல் `immersiveSticky` fullscreen mode-க்கு request செய்கிறது.
- `app.dart`-இன் `KallahApp`-ஐ open செய்கிறது.
- SQLite database-ஐ இங்கே open/create செய்யவில்லை.
- **Android OS version-ஐப் பொறுத்து system bars hide ஆகாமல் இருக்கலாம்.** Windows native fullscreen இந்த file-ல் implement செய்யப்படவில்லை.

### `lib/app.dart` — பொதுவான Application Shell

இந்த file தற்போது **shared UI/navigation-க்கு பொறுப்பு**:

1. Header: menu, logo, current page title, business name, alerts/help buttons.
2. Bottom navigation: ஆரம்பத்தில் **Home, Stock, Sales, People**, கடைசியில் fixed **More**. `features/more/` folder தேவையில்லை.
3. Drawer: enable செய்யப்பட்ட modules, நான்கு groups, Layout, About, Exit.
4. 4 themes: **Coral Red, Sunrise Orange, Ocean Blue, Royal Purple**. அவற்றின் palette code தற்போது `app.dart`-க்குள்ளேயே உள்ளது.
5. Layout → Icon rearrange: 2–5 shortcuts select/reorder; More கடைசியில் fixed.
6. Theme மற்றும் shortcut order-ஐ `AppDataProvider` மூலம் device preferences-ல் save/read செய்கிறது.
7. Main screen-ல் 2 seconds-க்குள் double Back வந்தால் Android app exit; submenu-களில் சாதாரண Back.
8. Dashboard தேர்வு செய்தால் `features/dashboard/dashboard_page.dart` open; **மற்ற modules தற்போது placeholder screen மட்டுமே**.

**பொறுப்பு:** எல்லா modules-க்கும் ஒரே Header, Drawer, Theme, Navigation. தனித்தனி module-ல் இதையே copy செய்ய வேண்டாம்.

## 5. `lib/core/common/` — எல்லா data-க்கும் பொதுவான வழி

இந்த folder-ஐ வைத்திருப்பதன் முக்கிய காரணம், **நாளை JSON-க்கு பதிலாக SQLite view/table வந்தாலும் UI code அதிகமாக மாற்ற வேண்டாமென்பது**.

### `app_data_provider.dart` — Common Data Provider

UI data வாங்கவும், அனுமதிக்கப்பட்ட local settings save செய்யவும் பயன்படும் **single entry point**.

| `resource` | இப்போது எங்கிருந்து data வருகிறது? | Result |
| --- | --- | --- |
| `modules` | `Data Inject/Modules/` folder-ன் JSON files | Module metadata list |
| `business` | `Data Inject/business.json` | Business name உள்ளிட்ட object |
| `dashboard` | `Modules/Dashboard.json` | Period-wise KPI மற்றும் chart object |
| `ui.theme` | Device `SharedPreferencesAsync` | Theme name |
| `ui.shortcuts` | Device `SharedPreferencesAsync` | Shortcut list |

```dart
final provider = AppDataProvider.shared;
final modules = await provider.read('modules');
final business = await provider.read('business');
final dashboard = await provider.read('dashboard');

await provider.write('ui.theme', data: 'coral');
await provider.write(
  'ui.shortcuts',
  data: ['dashboard', 'inventory', 'sales', 'people'],
);
```

- `read(resource, params: ...)` என்பது பொதுவான read interface. **`params` parameter தற்போது dashboard SQL filtering அல்லது period selection செய்யவில்லை.** Dashboard page தனக்கு வந்த JSON-ல் period-ஐ தேர்ந்தெடுக்கிறது.
- `write(...)` இப்போது **`ui.theme` மற்றும் `ui.shortcuts` மட்டுமே** support செய்கிறது.
- Sales/Purchase JSON data-வை runtime-ல் write செய்ய முயன்றால் `UnsupportedError` வரும்; fake save இல்லை.
- UI-ன் உள்ளே `rootBundle.loadString`, `jsonDecode`, direct SQL எழுதாமல் Provider-ஐ call செய்ய வேண்டும்.
- எதிர்கால SQLite adapter இந்த provider interface-க்குள்ளேயே இணைக்கப்படலாம்; **இன்று SQLite loader இல்லை**.

### `json_loader.dart` — Common JSON Loader

- `readObject(path)`: Flutter asset path-ஐ read செய்து JSON object-ஆக parse செய்கிறது.
- `readFolder(directory)`: Flutter AssetManifest-ல் உள்ள JSON files-ஐ கண்டுபிடித்து, ஒரே folder-ன் files-ஐ parallel-ஆக read செய்கிறது.
- JSON தவறான format என்றால் error தருகிறது.
- **இதன் வேலை file read + parse மட்டும்.** Business rules, KPI total கணக்கீடு, SQLite table creation இதன் வேலை இல்லை.

**Data flow:**

```text
Flutter UI
    |
    v
AppDataProvider.read('dashboard')
    |
    v
JsonLoader.readObject('.../Modules/Dashboard.json')
    |
    v
DashboardPage -> KPI cards + line chart
```

**Theme/icon settings** மட்டும் `AppDataProvider`-லிருந்து `SharedPreferencesAsync`-க்கு செல்கின்றன; அவை bundled JSON files-ல் save ஆகவில்லை.

## 6. `lib/core/database/` — Database-க்கான திட்டமிட்ட இடம்

### `app_database.dart` — தற்போது காலி

எதிர்காலத்தில் **ஒரே SQLite connection, open/close, database version/migrations** போன்ற code-ஐ வைக்க திட்டமிடப்பட்ட file. தற்போது எந்த database-யும் initialize செய்யவில்லை.

### `database_tables.dart` — தற்போது காலி

எதிர்கால approved SQLite table/index definitions எழுதத் திட்டமிடப்பட்ட file. **தற்போது CREATE TABLE code இல்லை.**

### `Default Data Injecting.dart` — தற்போது காலி

எதிர்கால default seed data கொடுக்க ஒதுக்கிய placeholder. **App startup-ல் seed inject ஆகவில்லை.**

### `Data Inject/data_inject.dart` — தனியான manual helper

இது `json_loader.dart` போல UI data fetch செய்வதற்கான file **அல்ல**.

- ஏற்கெனவே **open ஆகிய SQLite Database** இருந்தால், கொடுக்கப்பட்ட JSON rows-ஐ tables-க்கு import செய்யும் helper.
- `jsonTableMappings`-ல் `category.json → categories`, `Products.json → products` என்ற mappings உள்ளன.
- `injectConfiguredJson(database: ..., readJson: ...)` developer வெளிப்படையாக call செய்தால் மட்டுமே செயல்படும்.
- Duplicate-ஐ unique keys வைத்து skip செய்யவும், transaction மூலம் imports செய்யவும் code உள்ளது.
- **இது தற்போது App startup-க்கு connect செய்யப்படவில்லை.** Tables இல்லாத நிலையில் import இயங்காது.
- தற்போதைய sample JSON files `SQLiteTableData/`-ல் இருக்கின்றன; அந்த folder-ஐப் படிக்கும் `readJson` callback வேண்டும். Existing importer தனியாக அங்கே தேடிப் படிப்பதில்லை.

### `Data Inject/SQLiteTableData/`

| File | இப்போது உள்ள data | நோக்கம் |
| --- | --- | --- |
| `category.json` | காலியான JSON array `[]` | எதிர்கால categories import மாதிரி |
| `Products.json` | காலியான JSON array `[]` | எதிர்கால products import மாதிரி |

இந்த இரண்டு files-உம் **Dashboard/Module UI data source அல்ல**. `pubspec.yaml`-ல் இவை current app assets-ஆகப் பதிவு செய்யப்படவில்லை.

### `Data Inject/business.json`

தற்போது business name:

```json
{
  "name": "Aadhavan Home and Hardware"
}
```

இது `AppDataProvider.read('business')` மூலம் `app.dart`-க்கு வருகிறது; அங்கே Header/Drawer-ல் business name காட்டப்படுகிறது.

## 7. `Data Inject/Modules/` — 15 Module JSON files

**இந்த folder ஏன்?** ஒவ்வொரு business module-ன் visibility, title, icon, order, group போன்ற metadata-வை Dart code-ல் hardcode செய்யாமல் JSON-ல் வைக்க.

**எல்லா 15 files-க்கும் பொதுவான fields:**

```json
{
  "id": "sales",
  "title": "Sales & Billing",
  "group": "YOUR SHOP",
  "icon": "point_of_sale",
  "order": 3,
  "status": "enable"
}
```

- `status: "enable"` → Drawer-ல் காண்பி; பொருந்தும் shortcut இருந்தால் bottom bar-லும் காண்பி.
- `status: "disable"` → அந்த module-ஐ navigation-ல் skip செய்.
- `group` → Drawer-ல் எந்த heading-ன் கீழ் வரவேண்டும்.
- `order` → Module வரிசை.
- `icon` → UI-ல் பயன்படுத்தப்படும் icon key.
- Bundled JSON என்பதால் **file change செய்த பிறகு Flutter app rebuild/redeploy தேவை**; இது live SQLite update இல்லை.

### 15 files எந்த group-ல்?

| Drawer group | Files |
| --- | --- |
| **YOUR SHOP** | `Dashboard.json`, `Inventory & Stock.json`, `sales & Billing.json`, `Orders & Tables.json` |
| **DAILY OPERATIONS** | `Purchase.json`, `Returns & Refunds.json`, `Cash Handling.json`, `Expenses.json` |
| **PEOPLE & PARTNERS** | `Customers.json`, `Suppliers.json`, `Employees.json` |
| **BUSINESS MANAGEMENT** | `Branches.json`, `Assets & Maintenance.json`, `Administration.json`, `Reports & Analytics.json` |

### `Dashboard.json` மட்டும் கூடுதலாக என்ன வைத்திருக்கிறது?

Module fields-உடன் `dashboard` object-உம் சேர்க்கப்பட்டுள்ளது:

- `defaultPeriod`: ஆரம்பத்தில் select ஆக வேண்டிய period.
- `periods.today`: 8 KPI cards + 1 chart point.
- `periods.last_7_days`: 8 KPI cards + 7 chart points.
- `periods.last_30_days`: 8 KPI cards + 30 chart points.
- ஒவ்வொரு KPI-யிலும் title, displayed value, description, icon போன்றவை.
- ஒவ்வொரு chart point-லும் date label, numeric value, display text.
- **Values அனைத்தும் sample/mock data; real Sales database-லிருந்து வரவில்லை.**

## 8. `lib/features/` — 15 direct business module folders

| Folder | Responsibility | Current implementation |
| --- | --- | --- |
| `administration/` | Shop administration, Excel/CSV import | Existing `data_import_page.dart`, `data_import_service.dart` |
| `assets/` | Assets / maintenance | Placeholder |
| `branches/` | Shop branches | Placeholder |
| `cash/` | Cash handling | Placeholder |
| `customers/` | Customers | Placeholder |
| `dashboard/` | Home/Dashboard KPI view | Existing `dashboard_page.dart` |
| `employees/` | Employees | Placeholder |
| `expenses/` | Expenses | Placeholder |
| `inventory/` | Inventory / stock | Folder placeholder; Stock WhatsApp smoke-test UI is currently in `app.dart` |
| `orders/` | Orders / tables | Placeholder |
| `purchase/` | Purchase | Placeholder |
| `reports/` | Reports & analytics | Placeholder |
| `returns/` | Returns & refunds | Placeholder |
| `sales/` | Sales / billing | Placeholder |
| `suppliers/` | Suppliers | Placeholder |

`home/` மற்றும் `people/` — navigation-hub placeholders மட்டும். `more/` directory இல்லை; More action shared shell-ல் தொடர்ந்து இருக்கும்.

### `features/dashboard/dashboard_page.dart`

இதன் வேலை **Provider கொடுத்த data-வை UI-ல் காட்டுவது**:

- `AppDataProvider.shared.read('dashboard')` மூலம் data வாங்குகிறது.
- Today / Last 7 Days / Last 30 Days dropdown.
- JSON array-ல் இருக்கும் அளவுக்கு KPI cards render.
- JSON chart points-ஐ `CustomPainter` line chart-ஆக வரைகிறது.
- Previous / Next மூலம் trend point பார்க்கலாம்.
- Chart-க்கு pixel positions மட்டும் கணக்கிடுகிறது; **Sales totals கணக்கிடுவதில்லை**.
- Theme colors `Theme.of(context)` மூலம் வருவதால் shared theme-க்கு பொருந்தும்.

## 9. `lib/core/theme/`, `lib/core/widgets/` — ஏன் காலியாக?

- `core/theme/.gitkeep`: எதிர்கால common theme system-க்கு ஒதுக்கிய folder. தற்போது நான்கு theme palettes `lib/app.dart`-ல்தான் உள்ளன.
- `core/widgets/.gitkeep`: பல modules-ல் reuse செய்யக்கூடிய widgets வைக்கும் எதிர்கால இடம். தற்போது common Header/Drawer/Bottom navigation `lib/app.dart`-ல்தான் உள்ளன.
- இவற்றை நிரப்புவதற்காக மட்டும் புதிய code/files உருவாக்க வேண்டாம். **Existing code-ஐ reuse செய்வதே முதலில்.**

## 10. `lib/Debug/` — Developer debugging helper

`sqlite_table_viewer.dart`:

- `SQLiteTableViewer(database: ...)`-க்கு ஏற்கெனவே open ஆன SQLite `Database` வேண்டும்.
- DB-யில் இருக்கும் table names, selected table rows/columns காட்டும் viewer.
- 100 rows per page என்ற pagination, horizontal table scroll போன்ற UI code உள்ளது.
- **தற்போதைய KALLAH main navigation-ல் இணைக்கப்படவில்லை**; database connection தானாக உருவாக்குவதுமில்லை.
- Developer/debug purpose; இதை actual business module என்று நினைக்கக்கூடாது.

## 11. `test/` மற்றும் `.ai/`

### `test/widget_test.dart`

தற்போது code-ல் உள்ள test definitions:

1. 15-module UI, Home/More, Drawer, Layout, four themes, Icon rearrange காணப்படுகிறதா?
2. Dashboard Today, 7 Days, 30 Days select செய்யும்போது JSON values/cards/chart வருகிறதா?
3. Common Provider `modules`, `business`, `dashboard` வாசிக்கிறதா? Unsupported Sales write error தருகிறதா?

**இவை repository-ல் எழுதப்பட்ட tests.** இந்த ஆவணம் எழுதும்போது Flutter analyzer/test/device execution செய்யப்படவில்லை; tests pass என்று உறுதிப்படுத்தவில்லை.

### `.ai/AGENT_RULES.md`

- எந்த repository/branch-ல் வேலை செய்ய வேண்டும்?
- File/folder change-க்கு முன் owner approval எப்படி பெற வேண்டும்?
- Reuse, minimal code, SQLite isolation, testing விதிகள்.
- AI agent (Codex, Antigravity, ChatGPT போன்றவை) கட்டாயம் படிக்க வேண்டிய document.

### `.ai/PROJECT_CONTEXT.md`

- பழைய திட்ட முடிவுகள், local-first இலக்கு, approved structure, development history.
- சில **முன்னாள் தேதியில் எழுதப்பட்ட status குறிப்புகள்** (எ.கா. app காலி) தற்போது பழையவை; அந்த நேரத்துக்கான வரலாற்றுப் பதிவு.
- **இந்த document-ன் structure/status பகுதி தற்போதைய GitHub branch-ஐ அடிப்படையாகக் கொண்டது.** Code மாற்றும்போதெல்லாம் இந்த ஆவணத்தையும் update செய்வதற்கு owner approval பெற வேண்டும்.

## 12. App-ல் data எப்படிச் செல்கிறது?

### A. App startup மற்றும் modules

```text
main.dart
    |
    v
app.dart / KallahApp
    |
    v
AppDataProvider.read('modules')
    |
    v
Activated device: local SQLite app_modules
Pre-activation preview: Data Inject/Modules JSON
    |
    v
Enabled module IDs -> Drawer + Bottom navigation
```

### B. Dashboard

```text
Home / Dashboard click
    |
    v
features/dashboard/dashboard_page.dart
    |
    v
AppDataProvider.read('dashboard')
    |
    v
JsonLoader -> Modules/Dashboard.json
    |
    v
Period dropdown -> JSON KPI cards + JSON line chart
```

### C. Theme / Icon layout save

```text
More -> Layout -> Theme / Icon rearrange
    |
    v
app.dart
    |
    v
AppDataProvider.write('ui.theme' / 'ui.shortcuts')
    |
    v
SharedPreferencesAsync (device storage)
```

Existing keys:
- `kallah.ui.theme.v1`
- `kallah.ui.shortcuts.v1`

இதனால்தான் app reopen செய்தாலும் saved theme/shortcuts restore செய்ய முயற்சிக்கிறது. **இந்த இரண்டு keys-ஐ மாற்றுவது தனியான migration இல்லாமல் செய்யக்கூடாது.**

### D. எதிர்கால SQLite (இப்போது இல்லை)

```text
Sales / Purchase / Stock UI
    |
    v
AppDataProvider.read / write
    |
    v
[எதிர்கால approved SQLite implementation]
    |
    v
Local SQLite tables / views
```

**இப்போது** `app_data_provider.dart` JSON/assets மற்றும் local UI preferences மட்டுமே handle செய்கிறது. `sqlite_loader.dart` எதுவும் உருவாக்கப்படவில்லை. Remote API calls, auto sync, transactional Sales/Purchase write ஆகியவை இன்னும் implement ஆகவில்லை.

## 13. எந்த மாற்றத்திற்கு எந்த file?

| செய்ய வேண்டிய மாற்றம் | முதலில் பார்க்க வேண்டிய file |
| --- | --- |
| App Header / Drawer / Bottom navigation / Exit | `lib/app.dart` |
| Eight themes / Icon rearrange | `lib/app.dart` |
| Business பெயர் மாற்றம் (bundled sample) | `lib/core/database/Data Inject/business.json` |
| Module enable / disable | Activated local `app_modules` SQLite; bundled JSON only initial seed/preview |
| Dashboard KPI text / value / chart point | `lib/core/database/Data Inject/Modules/Dashboard.json` |
| Dashboard card design / line chart drawing | `lib/features/dashboard/dashboard_page.dart` |
| UI data source / resource mapping | `lib/core/common/app_data_provider.dart` |
| JSON parsing / asset folder loading | `lib/core/common/json_loader.dart` |
| எதிர்கால SQLite open/close | `lib/core/database/app_database.dart` (SQLCipher implemented) |
| எதிர்கால SQLite table definitions | `lib/core/database/database_tables.dart` (existing schema) |
| Manual JSON → SQLite import helper | `lib/core/database/Data Inject/data_inject.dart` |
| SQLite table viewer | `lib/Debug/sqlite_table_viewer.dart` |
| Android launcher/build settings | `android/app/` |
| Flutter assets / dependencies | `pubspec.yaml` |
| Widget tests | `test/widget_test.dart` |
| AI rules / approvals | `.ai/AGENT_RULES.md` |
| Project history / architectural decisions | `.ai/PROJECT_CONTEXT.md` |

## 14. இனிமேல் code maintenance விதிகள்

1. **Source of truth**: `mani-baskar/App_Kallah_POS`, `v1.0.1` — user வேறு branch குறிப்பிடாவிட்டால்.
2. எந்த file/folder-ஐயும் **owner approval இல்லாமல் create, rename, delete, move, modify செய்யக்கூடாது**.
3. Code எழுதுவதற்கு முன் `.ai/AGENT_RULES.md`, `.ai/PROJECT_CONTEXT.md` மற்றும் தற்போதைய relevant files-ஐப் படிக்க வேண்டும்.
4. **Reuse first**: JSON read-க்கு `JsonLoader`, UI read/write-க்கு `AppDataProvider`, shared Header/Theme-க்கு உள்ள code-ஐ பயன்படுத்தவும்.
5. Feature UI-ல் direct `jsonDecode(rootBundle...)`, புதிய SQLite connection, duplicated data loader ஆகியவற்றைத் தவிர்க்கவும்.
6. SQLite tables/queries/imports உருவாக்கும் முன் **schema, affected files, காரணம்** சொல்லி approval பெற வேண்டும்.
7. பழைய `Dev_v01` repository **reference மட்டும்**; copy/modify/push தானாக செய்யக்கூடாது.
8. இந்த folder-structure document **code-ஐ மாற்ற அனுமதி தருவதில்லை**; விளக்கத்துக்கான ஆவணம் மட்டுமே.
9. ஒவ்வொரு task-க்கும் மாற்றப்பட்ட files, செய்த checks, commit SHA, செய்யாத tests ஆகியவற்றைத் தெளிவாக report செய்ய வேண்டும்.

---

**சுருக்கம்:** `lib/app.dart` = common UI shell; `lib/core/common/` = common data path; `lib/features/` = ஒவ்வொரு module UI; `Data Inject/Modules/` = தற்போதைய JSON data; `database/` = எதிர்கால SQLite boundary; `.ai/` = strict approval rules; `docs/` = மனிதர்களுக்குப் புரியும் project விளக்கங்கள்.


## 2026-11-21 Inventory & Stock — நடைமுறை

### 7 approved submodules

| Tab | Dart file | பொறுப்பு |
| --- | --- | --- |
| Overview | `inventory_overview_page.dart` | stock value, low/out status, activity |
| Products | `inventory_products_page.dart` | product/barcode/category/unit, branch price, opening stock |
| Categories & Units | `inventory_categories_units_page.dart` | category & unit add/edit |
| Stock Balance | `inventory_stock_balance_page.dart` | branch stock search/filter |
| Count & Adjust | `inventory_count_adjustment_page.dart` | physical count → delta-only adjustment |
| Stock Ledger | `inventory_stock_ledger_page.dart` | movement history (recent 200) |
| Reorder & Alerts | `inventory_reorder_alerts_page.dart` | low/out alerts; purchase suggestions only |

**UI:** `inventory_page.dart` existing `lib/ui_kit/sub_module_navigation.dart` Template 03 / `UiSubModuleStyle.iconLabelTabs`-ஐ use செய்கிறது. Long-press reorder `lib/core/common/app_data_provider.dart` வழி device-local `ui.inventory.tabs` preference-ல் save ஆகிறது. Administration-ன் Template 04 மாறாது.

**Data:** `inventory_service.dart` ஒன்றே local encrypted SQLite branch-scoped reads/adjustment writes-ஐ manage செய்கிறது. Existing `mst_items`, `mst_categories`, `mst_units`, `mst_branch_items`, `inv_stock_movements` tables மட்டும் reuse; புதிய DB table இல்லை. qty_milli / paise fixed-point math; Stock என்பது movement sum. `lib/features/administration/data_import_service.dart`-ன் local import permission, plan limit, transaction + opening-stock rules-ஐ product/category/unit/price edits reuse செய்கின்றன.

**Navigation:** `lib/app.dart` Stock shortcut → `InventoryPage` for activated DB. பழைய WhatsApp attachment demo `lib/core/common/test_page.dart`-ல் optional gallery tab மூலம் accessible. Common Test page-ல் business code duplicate பண்ணவில்லை.

**Boundary:** Supplier purchase order, sales deduction posting, returns, branch transfer, barcode global registry, batch expiry, manufacturing recipes போன்றவை future தனி module/approval. Inventory Ledger existing events மட்டும் display செய்கிறது. Unit precision மற்றும் parent category hierarchy வாசிக்க மட்டும்; edit இல்லை.

**QA:** `test/inventory_module_test.dart`-ல் quantity math + basic Overview/Alerts tests சேர்க்கப்பட்டன. Flutter/Dart SDK இல்லாத execution environment-ல் actual `flutter analyze` / test / Android/Windows build run செய்யப்படவில்லை. Repo push ≠ device validation.
