# KALLAH POS — Branches தொகுதி: செயல்பாட்டு எதிர்பார்ப்புகள்

**ஆவண வகை:** செயல்பாட்டு திட்டமும் ownership ஒப்பந்தமும்; இது code implementation அல்லது schema approval அல்ல.  
**Repository:** `mani-baskar/App_Kallah_POS`  
**Branch:** `v1.0.1`  
**கோப்பு:** `lib/features/branches/Functional Expectation.md`  
**ஆய்வு நாள்:** 21 நவம்பர் 2026  
**ஆவணப் பரப்பு:** 7 துணைத்தொகுதிகள், 67 தனித்தனி செயல்பாட்டு வரிசைகள், 21 cross-module தொடர்பு வரிசைகள்.

## அ. தொகுதி கண்ணோட்டம்

**தொகுதி பெயர்:** Branches — கிளை நிர்வாகம்.  
**Module visibility key:** `branches` (உண்மையான module ID; JSON preview-இல் இதே ID; activated UI-இல் `app_modules` பதிவே authoritative).  
**பணி:** சாதனம் அங்கீகரிக்கப்பட்ட **ஒரே நடப்பு branch**-ன் அடையாளம், branch-level configuration, சாதன/பணியாளர் ஒதுக்கீடுகளின் அனுமதிக்கப்பட்ட காட்சி மற்றும் எதிர்கால branch-transfer workflow ஆகியவற்றை ஒருங்கிணைத்தல்.  
**சுருக்கம்:** மற்ற modules-ன் sales, inventory, payroll, licenses, analytics, dues ஆகிய business logic-ஐ duplicate செய்யாமல் branch-specific orchestration மற்றும் அனுமதிக்கப்பட்ட வழிசெலுத்தல் மட்டும்.  
**துணைத்தொகுதிகள் (7):** கண்ணோட்டம் · கிளை விவர நிர்வாகம் · சாதன நிர்வாகம் · பணியாளர் கிளை ஒதுக்கீடு · கிளைச் செயல்பாட்டு அமைப்புகள் · கிளைகளுக்கு இடையிலான சரக்கு மாற்றம் · தற்போதைய கிளைச் செயல்திறன்.

**உறுதி செய்யப்பட்ட code நிலை:**

| நிலை | சரிபார்க்கப்பட்ட தகவல் |
|---|---|
| Implemented | `lib/features/branches/` ஏற்கெனவே உள்ளது; தற்போதைக்கு `.gitkeep` மட்டும். Branches page, service மற்றும் ஏழு tabs இன்னும் இல்லை. |
| Implemented | `lib/core/database/Data Inject/Modules/Branches.json`-ல் `id: branches`, தலைப்பு, icon மற்றும் preview status உள்ளன; activated navigation local SQLite `app_modules` config-இலிருந்து இயங்குகிறது. |
| Implemented | `lib/app.dart` module registry-ஐ வாசிக்கிறது; Branches-க்கு dedicated route இல்லை, generic placeholder தான் திறக்கிறது. |
| Implemented | `AppDatabase`-ல் activated tenant/branch context, branch-scoped roster read, branch-scoped feature read உள்ளன. `AppDataProvider` `branch.roster`, `branch.devices`, `branch.users`, `features` ஆகியவற்றை வாசிக்க முடியும். |
| Implemented | `SystemSync`-ல் நடப்பு branch device/user roster மற்றும் centrally managed modules/features/plan snapshot-ஐ SQLite-க்கு பெறும் அடிப்படை பாதை உள்ளது; வழக்கமான system interval ஒரு மணி நேரம். இது Branches actions implement ஆனதற்கான சான்றல்ல. |
| Implemented | பகிரப்பட்ட `UiSubModuleNavigation`-ல் Overview எப்போதும் முதலில், swipe active tab-ஐத் தெரிவிக்கச் செய்தல், 5-second inactivity auto-hide, selected tab-ஐ scroll செய்து காட்டுதல் உள்ளன; Branches page இதைப் பயன்படுத்தத் தொடங்கவில்லை. |
| Proposed | கீழேயுள்ள branch-specific screens, permission-guarded views, configuration மற்றும் local workflow. |
| Future | மைய அனுமதியுடனான create/deactivate/reassign; இரு கிளை ஒத்துழைப்புடன் முழு stock transfer; Credit மற்றும் தனி multi-branch admin app integration. |

**முக்கிய scope முடிவு:** முந்தைய ஆரம்ப உரையாடலில் சொல்லப்பட்ட “எல்லா Branches”, “Branch Comparison”, “Branch Ranking”, “Cross-branch Profit/Sales” போன்ற கருத்துகள், பின்னர் உறுதி செய்யப்பட்ட கடுமையான single-branch POS விதிக்கு முரணானவை. **இந்த POS-ல் அவை இடம்பெறக்கூடாது.** எதிர்காலத்தில் தனியான authorized administration app உருவானால் அது இந்த scope-க்கு வெளியே தனியாகத் திட்டமிடப்பட வேண்டும்.

### பொதுவான செயல்பாட்டு / அனுமதி நிபந்தனைகள்

1. அனைத்து business read/write-களும் சாதனத்தின் activated/authorized `branch_id` மற்றும் tenant context கொண்ட **local SQLCipher SQLite** மூலம் மட்டுமே. UI parameter, QR, deep link அல்லது user input கொடுத்த வேறு branch ID-ஐ நம்பக் கூடாது.
2. Hosting database-ஐ live business query engine ஆகப் பயன்படுத்தக் கூடாது; மைய policy/metadata distribution, backup, sync relay மட்டும். ஒவ்வொரு branch-லும் தன் local operation மட்டுமே செய்கிறது.
3. Module hide/show: activated local `app_modules`-இல் `branches` enabled `0` = Hide, `1` = Show. Submodule மற்றும் function visibility ஆகியவை local `app_features`-இல் தீர்மானிக்கப்பட வேண்டிய **expected behaviour**; தற்போதைய Branches enforcement implementation **இல்லை**.
4. Submodule visibility key உதாரணம் `branches.staff_allocation`; function visibility key உதாரணம் `branches.staff_allocation.temporary_transfer_request`. `0` என்றால் screen, button, chart, option, action, shortcut, menu, deep link entry point அனைத்தும் hide/disable ஆக வேண்டும். `1` என்றாலே unconditional permission கிடையாது.
5. ஒவ்வொரு direct invocation-க்கும் tenant + branch + authenticated user + role + plan + module + submodule + function policy validation கட்டாயம். Access மறுக்கப்பட்டால் பொருத்தமான “அனுமதி இல்லை / Plan upgrade தேவை” செய்தி; மறைக்கப்பட்ட தகவல் response-இல் கூட இருக்கக் கூடாது. Offline cached policy தவறானதாக இருந்தால் பாதுகாப்பான deny.
6. ஒரே செயலுக்கு **ஒரே canonical feature key**. Consumer module தனி key உருவாக்காது; owner canonical key-ஐப் பயன்படுத்தும். கீழே மற்ற modules-க்கு முன்மொழியப்பட்ட keys இன்னும் `Needs Verification`; அதிகாரப்பூர்வ registry-யில் ஏற்கெனவே வேறு key இருந்தால் அதையே reuse செய்ய வேண்டும்.
7. Naming: lowercase `snake_case`, dot-separated `<owner_module>.<owner_submodule>.<function>`. Actual folder `branches/`, module ID `branches`; `Administration`-க்கான actual ID `administration` — `admin.*` என்ற எடுத்துக்காட்டு implementation-இல் உறுதிசெய்யப்படவில்லை.
8. பணியாளர் சம்பளம், attendance, customer/supplier credits, payment, purchase, stock ledger, detailed reporting, license mutation ஆகியவற்றை Branches-க்குள் implement செய்ய வேண்டாம்.
9. Device count limit மற்றும் staff count limit தனித்தனி. Mini/Silver/Gold/Diamond plan-களின் சட்டப்படி அனுமதிக்கப்பட்ட எண்ணிக்கைகளை verified policy-இலிருந்து வாசிக்க வேண்டும்; எண்ணிக்கையை இங்கு hardcode செய்ய வேண்டாம்.
10. பிற branch-களின் operations, sales, profit, cash, staff, customer, report, inventory ஆகியவற்றை SQLite-க்கு import, sync அல்லது display செய்யக் கூடாது. Transfer போன்ற exceptional interaction-க்கும் **destination branch அடையாளத்தின் குறைந்தபட்ச metadata மற்றும் அந்த transfer-க்குரிய addressed message** மட்டும் எதிர்கால explicit approval-க்கு உட்பட்டு அனுமதிக்கப்படலாம்.
11. Shared tab template-ஐ மீண்டும் உருவாக்க வேண்டாம்: Overview tab முதலிடத்தில், reorder செய்ய முடியாது; மற்ற tabs reorder capability approval-க்கு உட்பட்டது; active tab கண்ணுக்குத் தெரிய scroll, 5 வினாடி idle auto-hide, scroll/touch-இல் மீள்தோற்றம், நீளமான title truncate ஆகாமல் இருப்பது.
12. Local write-க்குப் பின்பு sync queue/backup follow-up மட்டுமே; network connection இல்லாததால் நடப்பு branch operation தடுக்கப்படக் கூடாது. Conflicting central-owned identity edits-ஐ local override செய்யக்கூடாது.

## ஆ. துணைத்தொகுதிகளின் செயல்பாட்டு அட்டவணைகள்

### 1. கண்ணோட்டம்

**நோக்கம்:** இயக்கப்பட்ட சாதனத்துக்குரிய ஒரே branch-ன் அடையாளம், தயார்நிலை, அனுமதிக்கப்பட்ட சுருக்கம் மற்றும் வழிசெலுத்தலைக் காட்டுதல்.

**காட்சிப் பொருட்கள்:** Branch பெயர், Code, நிலை, முகவரி சுருக்கம், திறந்திருக்கும் நேரம், உள்ளூர் தயார்நிலை, சாதன/பணியாளர் குறிகாட்டிகள், ஒத்திசைவு குறிப்பு.

**துணைத்தொகுதி visibility key:** `branches.overview`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| தற்போதைய கிளை அடையாள அட்டை | இயக்கப்பட்ட branch பெயரும் Code-உம் மட்டும் காட்டுதல்; வேறு branch தேர்வி இல்லை. | `branches.overview.current_branch_identity` | Branches / Overview | Branches, Dashboard, Administration | Activation session → அனுமதிக்கப்பட்ட SQLite branch அடையாளம் → UI | Proposed |
| அங்கீகரிக்கப்பட்ட கிளை எல்லை அறிவிப்பு | அனைத்து கணக்குகளும் இந்த branch-க்கு மட்டுமே உட்பட்டவை என்பதை வெளிப்படுத்துதல். | `branches.overview.branch_scope_notice` | Branches / Overview | எல்லா module திரைகளும் | சாதனத்தின் branch context → பகிரப்பட்ட அனுமதி சரிபார்ப்பு → எல்லைக் குறிப்பு | Proposed |
| கிளை செயலில் உள்ளதா? | செயலில் / செயலிழந்தது / தகவல் புதுப்பிக்கப்படவில்லை ஆகிய நிலைகளைத் தெளிவாகக் காட்டுதல்; செயலிழந்தால் பாதுகாப்பான கட்டுப்பாடு. | `branches.overview.branch_status` | Branches / Overview | Dashboard, Administration | SQLite-ல் அங்கீகரிக்கப்பட்ட கிளை metadata → status card | Proposed |
| கிளை தொடர்பு சுருக்கம் | முகவரி, தொடர்பு எண், வணிக வகை ஆகிய அனுமதிக்கப்பட்ட அடையாளப் பதிவுகளை மட்டும் காட்டுதல். | `branches.overview.contact_summary` | Branches / Overview | Customers, Suppliers | நடப்பு branch profile → பார்வை மட்டும் | Proposed |
| இன்றைய திறப்பு நேரக் குறிப்பு | உள்ளூர் நேரப்படி இந்த branch-ன் திட்டமிட்ட நேரத்தைச் சுருக்கமாகக் காட்டுதல்; live open-now என ஊகிக்காதே. | `branches.overview.today_schedule` | Branches / Overview | Orders, Sales | Branch Configuration → உள்ளூர் நேர/நாள் கணிப்பு → UI | Proposed |
| Branch சாதனச் சுருக்கம் | அனுமதிக்கப்பட்ட branch சாதனங்களின் எண்ணிக்கை/நிலையை வாசித்துக் காட்டுதல்; license மாற்றம் செய்யாது. | `administration.license_devices.branch_device_summary` | Administration / License & Devices | Branches / Overview, Device Management | SystemSync roster → SQLite → மறுபயன்பாட்டு சுருக்கம் | Proposed |
| Branch பணியாளர் சுருக்கம் | இங்கு ஒதுக்கப்பட்ட செயலில் உள்ள பணியாளர் எண்ணிக்கை மட்டும்; சம்பளம் மற்றும் பிற branch roster இல்லை. | `employees.overview.branch_staff_count` | Employees / Overview | Branches / Overview, Staff Allocation | அங்கீகரிக்கப்பட்ட staff roster → SQLite → எண்ணிக்கை | Proposed |
| கிளைச் செயல்பாட்டு விரைவு இணைப்புகள் | அனுமதிக்கப்பட்ட அமைப்பு, சாதனம், பணியாளர், பரிமாற்றப் பக்கங்களுக்கு மட்டும் செல்லுதல். | `branches.overview.quick_navigation` | Branches / Overview | Branches-ன் மற்ற ஆறு tabs | Module + submodule + function permission → செல்லத் தகுதியான இணைப்புகள் | Proposed |

### 2. கிளை விவர நிர்வாகம்

**நோக்கம்:** தற்போதைய branch-ன் அதிகாரப்பூர்வ அடையாளம் மற்றும் விவரங்களைப் பாதுகாப்பாகப் பார்க்கவும், பின்னர் அனுமதிக்கப்பட்ட மைய மாற்றக் கோரிக்கைகளை ஆதரிக்கவும்.

**காட்சிப் பொருட்கள்:** Branch Code, பெயர், வகை, முகவரி, தொடர்பு, logo குறிப்பு, செயல் நிலை, மாற்ற வரலாறு/கோரிக்கை நிலை.

**துணைத்தொகுதி visibility key:** `branches.branch_management`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| கிளை விவரக் காட்சி | தற்போதைய branch-ன் profile மட்டும் முழுமையாகக் காட்டுதல். | `branches.branch_management.profile_view` | Branches / Branch Management | Administration, Dashboard | உள்ளூர் அனுமதிக்கப்பட்ட branch metadata → profile view | Proposed |
| மாறாத கிளை Code காட்சி | Activation-இல் இணைக்கப்பட்ட Code-ஐ read-only காட்டுதல்; புதிய Code உருவாக்க/மாற்றக் கூடாது. | `branches.branch_management.branch_code_readonly` | Branches / Branch Management | Sales, Imports, Administration | Activation → SQLite branch code → read-only | Proposed |
| முகவரி மற்றும் தொடர்பு விவரங்கள் | தொலைபேசி, முகவரி, வழிகாட்டும் தொடர்பு போன்ற profile fields-ஐ மட்டும் காட்டுதல். | `branches.branch_management.contact_address_view` | Branches / Branch Management | Customers, Suppliers, Invoices | தற்போதைய branch profile → அனுமதிக்கப்பட்ட display | Proposed |
| வணிக வகை / அடையாளம் | Tea shop, grocery போன்ற வணிக வகை மற்றும் branch display identity-ஐக் காட்டுதல். | `branches.branch_management.business_identity` | Branches / Branch Management | Orders, Inventory, Dashboard | உள்ளூர் branch metadata → அடையாள அட்டை | Proposed |
| கிளை logo முன்னோட்டம் | இந்த branch-க்கு இணைக்கப்பட்ட branding-ஐக் காட்டுதல்; மற்ற branch படத் தரவு இறக்குமதி இல்லை. | `branches.branch_management.logo_preview` | Branches / Branch Management | Sales, Administration | Local branch branding reference → அனுமதிக்கப்பட்ட preview | Proposed |
| செயல்நிலை விவரங்கள் | Active/Inactive நிலை மற்றும் செயலிழப்பால் ஏற்பட்ட விளைவுகளைப் பார்வையிடுதல். | `branches.branch_management.status_details` | Branches / Branch Management | Administration, Activation | மையத்திலிருந்து கிடைத்த நிலை → SQLite → read-only display | Proposed |
| Profile மாற்றக் கோரிக்கை | உரிமையுள்ள பயனர் உள்ளூரில் திருத்தக் கோரிக்கையைச் சேமித்து, நிர்ணயிக்கப்பட்ட மைய அனுமதி workflow-க்கு பின்னர் அனுப்புதல்; server-owned அடையாளத்தை நேரடியாக overwrite செய்யாது. | `branches.branch_management.profile_change_request` | Branches / Branch Management | Future Integration: Admin application | உள்ளூர் வரைவு → ஒப்புதல் கோரிக்கை → மையப் பதில் → SystemSync | Future |
| புதிய கிளை உருவாக்கக் கோரிக்கை | POS-ல் வேறு branch-க்குச் செல்லாமல், எதிர்கால தனி மைய நிர்வாகத்தில் புதிய branch கோரும் செயல்; POS entry point இயல்பாக மறைவு. | `branches.branch_management.new_branch_request` | Branches / Branch Management | Future Integration: Admin application | மைய நிர்வாக workflow மட்டும்; POS-க்கு பிற branch operations வராது | Future |
| கிளை செயலிழக்கக் கோரிக்கை | இயங்கும் device-ஐத் திடீரென வேறு branch-க்கு மாற்றாமல், உரிமையாளர் ஒப்புதல்/பாதுகாப்பு சரிபார்ப்புடன் எதிர்கால மையக் கோரிக்கை. | `branches.branch_management.deactivation_request` | Branches / Branch Management | Future Integration: Administration, Activation | ஒப்புதல் workflow → மைய நிலை → அனுமதிக்கப்பட்ட உள்ளூர் update | Future |

### 3. சாதன நிர்வாகம்

**நோக்கம்:** தற்போதைய branch-க்கு ஒதுக்கப்பட்ட POS சாதனங்களைப் பார்க்கும் consumer திரை; license, activation, revoke போன்ற செயல்களின் canonical owner Administration ஆகும்.

**காட்சிப் பொருட்கள்:** சாதன label, தளம், நிலை, ஒதுக்கப்பட்ட பயனர்/role, அனுமதிக்கப்பட்ட சாதன எண்ணிக்கை, upgrade/access தகவல்.

**துணைத்தொகுதி visibility key:** `branches.device_management`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| கிளைக்குரிய சாதனப் பட்டியல் | இந்த branch-ன் Android/Windows சாதனங்களை மட்டும் பட்டியலிடுதல். | `administration.license_devices.assigned_device_list` | Administration / License & Devices | Branches / Device Management | SystemSync branch.devices → SQLite roster → consumer UI | Proposed |
| சாதன platform மற்றும் நிலை | Label, Android/Windows platform, active/disabled நிலையை காட்டுதல். | `administration.license_devices.device_status` | Administration / License & Devices | Branches / Device Management | Branch roster → status card | Proposed |
| சாதனத்துடன் இணைக்கப்பட்ட பயனர் | சாதனம் எந்த நடப்பு branch பயனருடன் இணைக்கப்பட்டுள்ளது என்பதை மட்டும் காட்டுதல். | `administration.license_devices.device_user_binding` | Administration / License & Devices | Branches / Device Management, Employees | Branch roster → permitted user label/role | Proposed |
| Plan சாதன வரம்பு காட்சி | Organization plan-ன் மொத்த device cap மற்றும் அனுமதிக்கப்பட்ட branch பயன்பாட்டை policy அனுமதிக்கும் அளவிற்கு மட்டும் காட்டுதல்; பிற branch சாதன விவரம் காட்டாது. | `administration.license_devices.device_limit_view` | Administration / License & Devices | Branches / Device Management | Local plan snapshot → சாதன வரம்பு சுருக்கம் | Proposed |
| புதிய சாதன activation நுழைவிடம் | சாதன activation flow-ஐ Administration/Activation உரிமையுடன் பயன்படுத்துதல்; இங்கிருந்து duplicate activation உருவாக்காதே. | `administration.license_devices.device_activation` | Administration / License & Devices | Branches / Device Management | Activation policy → license/device validation → அனுமதிக்கப்பட்ட branch binding | Future |
| சாதன மாற்றீடு / மீளஒதுக்கீடு | Owner-authorized மைய workflow கிடைத்த பின் மட்டும் replace/reassign கோரிக்கை; current POS branch தானாக மாற்றப்படாது. | `administration.license_devices.device_reassignment` | Administration / License & Devices | Branches / Device Management | கோரிக்கை → மைய அனுமதி → session validation → SystemSync | Future |
| சாதன அணுகலை ரத்து செய்தல் | Revocation மையத்தில் நடந்தால் உள்ளூர் policy refresh-இல் அணுகல் முடக்கம்; இங்கு சுயமாக மற்ற branch சாதனம் revoke செய்யாது. | `administration.license_devices.device_revoke` | Administration / License & Devices | Branches / Device Management | மைய அனுமதி → பாதுகாப்பான session invalidation | Future |
| சாதன மாற்ற audit பார்க்க | சாதன ஒதுக்கீடு/தடை மாற்றங்களுக்கான நடப்பு branch-க்கு பொருந்தும் authorized audit மட்டும் காட்டுதல். | `administration.access_security.device_audit_view` | Administration / Access & Security | Branches / Device Management | அனுமதிக்கப்பட்ட audit metadata → filtered read-only view | Future |

### 4. பணியாளர் கிளை ஒதுக்கீடு

**நோக்கம்:** பணியாளர் profile அல்லது payroll அல்ல; இந்த branch-க்கான allocation, தற்காலிக/நிரந்தர மாற்றக் கோரிக்கை மற்றும் validity மட்டும்.

**காட்சிப் பொருட்கள்:** Branch roster, assignment role, effective dates, temporary/full-time status, requests, approval state, staff limit.

**துணைத்தொகுதி visibility key:** `branches.staff_allocation`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| தற்போதைய branch roster | இந்த branch-க்கு ஒதுக்கப்பட்ட நபர்களின் அனுமதிக்கப்பட்ட பட்டியலை மட்டும் காட்டுதல். | `branches.staff_allocation.current_roster` | Branches / Staff Allocation | Employees, Administration | SystemSync branch.users → SQLite → read-only assignment list | Proposed |
| ஒதுக்கீட்டின் நடப்பு நிலை | ஒவ்வொரு assignment-ன் active/inactive/current branch நிலையைப் பார்வையிடுதல். | `branches.staff_allocation.assignment_status` | Branches / Staff Allocation | Employees, Administration | Local branch assignment → display | Proposed |
| பணியாளர் profile இணைப்பு | Salary/attendance மாற்றமின்றி, Employee module-ன் அதிகாரப்பூர்வ profile-ஐ அதன் அனுமதியுடன் திறத்தல். | `employees.staff_management.employee_profile_view` | Employees / Staff Management | Branches / Staff Allocation | அதே branch employee reference → Employees canonical view | Proposed |
| கிளையில் பணியாளர் சேர்க்கும் கோரிக்கை | அங்கீகரிக்கப்பட்ட பயனரை நடப்பு branch roster-க்கு சேர்க்க கோரிக்கை; permission மற்றும் plan cap கட்டாயம். | `branches.staff_allocation.assignment_request` | Branches / Staff Allocation | Employees, Administration | Local request → validation → approved assignment feed | Future |
| நிரந்தர இடமாற்றக் கோரிக்கை | Full-time transfer-க்கு இருபுற அங்கீகாரம்/நாள் நிர்ணயம்; மற்ற branch பணியாளர் master list வெளிப்படுத்தப்படாது. | `branches.staff_allocation.permanent_transfer_request` | Branches / Staff Allocation | Future Integration: Employees, Administration | கோரிக்கை → மைய ஒப்புதல் → effective branch roster | Future |
| தற்காலிக இடமாற்றக் கோரிக்கை | From/To தேதி வரம்புள்ள temporary allocation; காலம் முடிந்தால் பழைய அனுமதி மீளச் சரிபார்க்கப்பட வேண்டும். | `branches.staff_allocation.temporary_transfer_request` | Branches / Staff Allocation | Future Integration: Employees, Administration | தேதி வரம்பு → approval → branch-specific roster | Future |
| இடமாற்ற effective-date சோதனை | Current date, validity, overlapping assignments, allowed branch access ஆகியவற்றை உறுதி செய்த பின்னரே access. | `branches.staff_allocation.assignment_validity_check` | Branches / Staff Allocation | Administration / Access & Security | Local assignment policy + IST-effective period → deny/allow | Future |
| Staff plan வரம்புச் சோதனை | Device cap மற்றும் staff cap-ஐ கலக்காமல் plan-ன் தனி staff cap-ஐச் சரிபார்த்தல்; விகிதங்கள் இறுதி செய்யப்படவில்லை. | `administration.license_devices.staff_limit_validation` | Administration / License & Devices | Branches / Staff Allocation, Employees | உள்ளூர் plan policy → staff allocation முன் validation | Future |
| Role மற்றும் branch access சரிபார்ப்பு | Employee, Senior Employee, Manager, Owner ஆகிய role access முடிவை Administration canonical policy-க்கு ஒப்படைத்தல். | `administration.access_security.branch_role_permission` | Administration / Access & Security | Branches / Staff Allocation | Local role/feature/branch policy → action-level authorization | Future |

### 5. கிளைச் செயல்பாட்டு அமைப்புகள்

**நோக்கம்:** ஒரு branch-க்கு மட்டும் பொருந்தும் business defaults/overrides-ஐப் பராமரித்தல்; வர்த்தக பரிவர்த்தனை இயந்திரத்தை மற்ற modules-லேயே வைத்தல்.

**காட்சிப் பொருட்கள்:** Opening hours, receipt branding, invoice prefix preference, printer, payment methods, service modes, timezone, validation மற்றும் ஒத்திசைவு நிலை.

**துணைத்தொகுதி visibility key:** `branches.branch_configuration`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| கடைத் திறப்பு நேர அமைப்பு | Weekday, holiday, special hours ஆகியவற்றின் branch-only settings-ஐப் பராமரித்தல். | `branches.branch_configuration.opening_hours` | Branches / Branch Configuration | Orders, Dashboard | Local branch settings → opening-hours consumers | Proposed |
| Receipt branding தேர்வு | Branch logo/கடைப் பெயர்/footer reference-ஐ அமைத்தல்; invoice rendering Sales-ன் பொறுப்பு. | `branches.branch_configuration.receipt_branding` | Branches / Branch Configuration | Sales & Billing | Local branch branding → Sales receipt layout | Proposed |
| Invoice prefix அமைப்பு | Branch-specific prefix/default sequence policy-ஐ நிர்ணயித்தல்; actual invoice number உருவாக்குதல் Sales-இன் பொறுப்பு. | `branches.branch_configuration.invoice_prefix` | Branches / Branch Configuration | Sales & Billing | Local branch preference → Sales canonical numbering validation | Proposed |
| Tax defaults வாசிப்பு | GST/tax policy-ஐ Administration உரிமையுள்ள shared control-லிருந்து வாசித்துக் காட்டுதல்; தனிப் tax engine உருவாக்காதே. | `administration.business_settings.tax_policy` | Administration / Business Settings | Branches / Branch Configuration, Sales | Local verified tax config → read-only preview | Future |
| Printer இணைப்பு அமைப்பு | இக்கிளைக்கான receipt printer selection மற்றும் test preference-ஐ நிர்ணயித்தல்; actual print Sales-க்கு. | `branches.branch_configuration.printer_binding` | Branches / Branch Configuration | Sales, Orders | Local branch device/peripheral preference → print consumer | Proposed |
| அனுமதிக்கப்பட்ட கட்டண முறைகள் | Cash/UPI போன்ற branch-enabled payment modes-ஐ அமைத்தல்; payment posting Cash/Sales-ல் மட்டும். | `branches.branch_configuration.allowed_payment_methods` | Branches / Branch Configuration | Sales, Cash Handling | Branch preference → checkout options | Proposed |
| Bill / receipt footer குறிப்பு | Branch-specific legal/footer வாசகத்தின் setting; duplicate invoice template இல்லை. | `branches.branch_configuration.receipt_footer` | Branches / Branch Configuration | Sales & Billing | Local branch text preference → billing output | Proposed |
| நேர மண்டலம் / மொழி முன்னிருப்பு | Branch operational timezone மற்றும் மொழி default; பரிவர்த்தனை நேரத்தை UI-யில் தவறாக மாற்றாதே. | `branches.branch_configuration.locale_time_defaults` | Branches / Branch Configuration | Orders, Employees, Sales | Local branch defaults → shared presentation | Proposed |
| Order service mode default | Takeaway, dine-in போன்ற இக்கிளை ஆதரிக்கும் சேவை mode-களை அமைத்தல்; order execution Orders-ன் பொறுப்பு. | `branches.branch_configuration.service_mode` | Branches / Branch Configuration | Orders & Tables | Branch service preferences → Orders options | Proposed |
| அமைப்புகள் முன்சரிபார்ப்பு | Branch scope, role permission, invalid combinations மற்றும் policy override-ஐ apply செய்வதற்கு முன் சோதித்தல். | `branches.branch_configuration.validate_draft` | Branches / Branch Configuration | Administration, Sales | Local draft → validation → save eligibility | Proposed |
| Offline-first அமைப்பு சேமிப்பு | அனுமதிக்கப்பட்ட branch-local preferences-ஐ முதலில் SQLite-ல் சேமித்தல்; centrally owned settings-க்கு உறுதி செய்யப்பட்ட policy இல்லாமல் overwrite இல்லை. | `branches.branch_configuration.save_local_preferences` | Branches / Branch Configuration | Administration, Sales, Orders | Local validation → SQLite → local consumers; sync policy Needs Verification | Future |

### 6. கிளைகளுக்கு இடையிலான சரக்கு மாற்றம்

**நோக்கம்:** வெளியனுப்பும் மற்றும் பெறும் branch இடையில் சரக்கு மாற்றக் கோரிக்கையைத் தனிப்பட்ட முறையில் ஒழுங்குபடுத்துதல்; stock ledger மற்றும் balance-ன் owner Inventory.

**காட்சிப் பொருட்கள்:** இலக்கு branch-ன் குறைந்தபட்ச அடையாளம், request items, quantity, dispatch, receiving, discrepancy, approval, transfer status, audit.

**துணைத்தொகுதி visibility key:** `branches.stock_transfer`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| இலக்கு branch குறைந்தபட்சத் தேர்வு | அனுமதிக்கப்பட்ட destination branch Code/பெயர் மட்டும்; அதன் sales, staff, stock, financial data இல்லை. | `branches.stock_transfer.destination_directory` | Branches / Stock Transfer | Future Integration: central branch directory | Approved destination metadata → selection; foreign operational data இல்லை | Future |
| சரக்கு மாற்ற வரைவு | நடப்பு source branch-இல் புதிய transfer request-ஐ offline-ஆகத் தொடங்குதல். | `branches.stock_transfer.create_draft` | Branches / Stock Transfer | Inventory | Current branch context → local transfer draft | Future |
| மாற்றப் பொருள் மற்றும் அளவு | Source branch catalog-இல் உள்ள பொருட்களைத் தேர்ந்து quantity/units உள்ளிடுதல். | `branches.stock_transfer.transfer_lines` | Branches / Stock Transfer | Inventory | Local branch item references → draft lines | Future |
| உள்ளூர் இருப்பு உறுதிப்பாடு | அளவு போதுமா என்பதை Inventory canonical stock check மூலம் மட்டுமே அறிதல்; இரண்டாவது ledger உருவாக்காதே. | `inventory.stock_balance.available_to_transfer` | Inventory / Stock Balance | Branches / Stock Transfer | Current branch SQLite stock → available quantity validation | Future |
| மாற்றக் கோரிக்கை அனுமதி | Owner/Manager policy மற்றும் required feature checks வெற்றி பெற்றால் மட்டும் approve; offline session-ல் record. | `branches.stock_transfer.approve_request` | Branches / Stock Transfer | Administration / Access & Security | Local request → role/feature validation → approved state | Future |
| Dispatch பதிவு | Source branch-இல் அனுப்பிய அளவு/நேரம்/actor பதிவு; source stock movement Inventory canonical logic-ல் மட்டுமே. | `branches.stock_transfer.confirm_dispatch` | Branches / Stock Transfer | Inventory, Administration | Approved request → local dispatch intent → Inventory movement → sync | Future |
| Transfer நிலை வரலாறு | Draft, pending, dispatched, received, rejected போன்ற state-களை source branch-க்கான அனுமதிக்கப்பட்ட request context-ல் காட்டுதல். | `branches.stock_transfer.status_timeline` | Branches / Stock Transfer | Inventory | Local transfer events → current branch tracking | Future |
| வருகை transfer inbox | இந்த device branch-க்கு முகவரியிடப்பட்ட transfer summary மட்டும்; மற்ற branch data replication செய்யக்கூடாது. | `branches.stock_transfer.inbound_inbox` | Branches / Stock Transfer | Future Integration: receiving branch POS | Approved addressed transfer envelope → local inbox | Future |
| வருகைப் பொருள் சரிபார்ப்பு | அனுப்பப்பட்ட எண்ணிக்கையும் பெறப்பட்ட எண்ணிக்கையும் பொருந்துமா என receiving branch local workflow-ல் சரிபார்த்தல். | `branches.stock_transfer.verify_receipt` | Branches / Stock Transfer | Inventory | Incoming envelope + physical count → local receiving validation | Future |
| பெறுதல் உறுதி | Receiving branch actor confirm செய்தால்தான் அதன் local Inventory canonical inbound movement. | `branches.stock_transfer.confirm_receipt` | Branches / Stock Transfer | Inventory | Verified receipt → current branch stock movement → acknowledgement | Future |
| பகுதி பெறுதல் / வித்தியாசம் | Short/excess/damaged பொருள் வேறுபாட்டை வைக்கவும், அனுமதியின்றி மறுபக்க இருப்பை மாற்றாமலும் இருத்தல். | `branches.stock_transfer.receipt_discrepancy` | Branches / Stock Transfer | Inventory, Returns & Refunds | Current branch discrepancy → reconciliation request | Future |
| ரத்து / நிராகரிப்பு கட்டுப்பாடு | State/role அடிப்படையில் மட்டுமே cancel அல்லது reject; ஏற்கெனவே பதிவான ledger-ஐ மௌனமாக அழிக்கக்கூடாது. | `branches.stock_transfer.cancel_or_reject` | Branches / Stock Transfer | Inventory, Administration | Authorized decision → compensating workflow if needed | Future |
| Duplicate sync பாதுகாப்பு | ஒரே transfer/ack retry ஆனாலும் source/target branch-ல் இருமுறை stock movement ஆகாத வகையில் idempotent flow வேண்டியது. | `branches.stock_transfer.idempotent_handoff` | Branches / Stock Transfer | Sync Engine, Inventory | Local outbox → permitted relay → local receiver apply; dedupe | Future |

### 7. தற்போதைய கிளைச் செயல்திறன்

**நோக்கம்:** ஒப்பீடு அல்லது ranking இல்லை; நடப்பு branch-ன் operational readiness மற்றும் பிற owner modules-ன் பாதுகாப்பான summary/deep-link மட்டும்.

**காட்சிப் பொருட்கள்:** Local branch health, sales snapshot, order queue, low stock, cash summary, staffing readiness, report link, privacy notification.

**துணைத்தொகுதி visibility key:** `branches.branch_performance`; `0` என்றால் tab, content, actions மற்றும் deep links அனைத்தும் மறைவு; `1` என்றாலும் function-level permission அவசியம்.

| UI / Function Name | Function Description | Canonical Feature Key | Function Owner | Used / Displayed In | Dependency / Data Flow | Status |
|---|---|---|---|---|---|---|
| கிளை இயக்கத் தயார்நிலை | Current branch-ன் basic operational checks மட்டும் காட்டுதல்; பிற branch செயல்பாடு இல்லை. | `branches.branch_performance.operational_readiness` | Branches / Branch Performance | Dashboard, Administration | Local branch status + allowed readiness indicators → UI | Proposed |
| நடப்பு கிளை Sales KPI | Sales figure-ஐ தனியாகக் கணக்கிடாமல் Dashboard canonical current-branch KPI-ஐ பயன்படுத்துதல். | `dashboard.overview.branch_sales_kpi` | Dashboard / Overview | Branches / Branch Performance | Dashboard-local SQLite summary → authorized embedded KPI | Proposed |
| திறந்த Order நிலை | இக்கிளையின் நிலுவையில் உள்ள orders count-ஐ Orders canonical summary-இலிருந்து காட்டுதல். | `orders.overview.active_orders_count` | Orders & Tables / Overview | Branches / Branch Performance | Orders local branch aggregate → overview | Proposed |
| குறைந்த Stock எச்சரிக்கை | இக்கிளையின் low stock count-ஐ Inventory Alerts-லிருந்து வாங்குதல். | `inventory.reorder_alerts.low_stock_summary` | Inventory / Reorder Alerts | Branches / Branch Performance | Inventory local branch alert summary → indicator | Proposed |
| நடப்பு கிளை பணியாளர் தயார்நிலை | அனுமதிக்கப்பட்ட staffing availability count மட்டும்; attendance/payroll Employee-க்கு சொந்தம். | `employees.overview.staffing_availability` | Employees / Overview | Branches / Branch Performance | Employee local branch summary → readiness indicator | Proposed |
| Cash shift நிலை சுருக்கம் | அங்கீகரிக்கப்பட்ட current-branch cash session status மட்டும்; closing Cash module-க்கு. | `cash.overview.current_shift_status` | Cash Handling / Overview | Branches / Branch Performance | Local cash session summary → badge | Proposed |
| Expense சுருக்க இணைப்பு | இக்கிளை expenses detail கணக்கை இங்கு duplicate செய்யாமல் Expenses screen-க்கு permission-gated link. | `expenses.overview.branch_expense_summary` | Expenses / Overview | Branches / Branch Performance | Expense summary owner → restricted deep link | Future |
| விரிவான அறிக்கை இணைப்பு | கடந்த கால/current-branch trends மற்றும் exports-க்கு Reports canonical screen-ஐத் திறத்தல்; branch ranking கிடையாது. | `reports.overview.branch_reports_navigation` | Reports & Analytics / Overview | Branches / Branch Performance | Branch-scoped Reports module → gated navigation | Future |
| Sensitive KPI privacy guard | உணர்வுள்ள தொகை மறைவதும் unlock ஆன பிறகே தெரியும் என்பதும் Dashboard shared policy-யுடன் ஒத்திருக்க வேண்டும். | `dashboard.overview.financial_privacy_guard` | Dashboard / Overview | Branches / Branch Performance | Shared privacy state + authorized feature → masked/unmasked view | Future |


## இ. தொகுதிகளுக்கிடையிலான சார்பு அட்டவணை

**குறிப்பு:** இந்த அட்டவணையின் வெளித் தொகுதி canonical keys பலவும் செயல்பாட்டு நோக்கில் முன்மொழியப்பட்டவை மட்டுமே; source module ஆவணம்/feature registry இல்லாவிட்டால் `Needs Verification`. அவற்றுக்காக இப்போதே feature row அல்லது code உருவாக்க அனுமதி வழங்கப்படவில்லை.

| Canonical Function Key | Primary Owner | Consumers | Expected Interaction |
|---|---|---|---|
| `branches.overview.current_branch_identity` | Branches / Overview | Dashboard, Administration | சாதனத்தின் நடப்பு branch context மட்டுமே; மாற்றுக் கிளைத் தேர்வு இல்லை. |
| `branches.branch_management.profile_view` | Branches / Branch Management | Administration, Sales, Customers, Suppliers | நடப்பு branch-ன் அடையாள metadata மட்டும்; பிற branch master/operations காட்சி இல்லை. |
| `administration.license_devices.assigned_device_list` | Administration / License & Devices | Branches / Device Management | மையத்தால் வழங்கப்பட்ட branch device roster-ஐ உள்ளூர் SQLite-இலிருந்து வாசித்தல். |
| `administration.license_devices.device_limit_view` | Administration / License & Devices | Branches, Employees | Plan device cap மற்றும் staff cap தனித்தனியாக; மற்ற branch device விவரம் வெளியிடக்கூடாது. |
| `administration.access_security.branch_role_permission` | Administration / Access & Security | Branches, Employees | Role + branch + feature policy அடிப்படையில் direct action validation. |
| `employees.staff_management.employee_profile_view` | Employees / Staff Management | Branches / Staff Allocation | Employee profile சம்பளம்/வருகை Employees-லேயே; Branches assignment மட்டும். |
| `branches.staff_allocation.temporary_transfer_request` | Branches / Staff Allocation | Employees, Administration | Full-time/temporary effective-date கோரிக்கை; எதிர் branch roster அறிய அனுமதி இல்லை. |
| `branches.branch_configuration.invoice_prefix` | Branches / Branch Configuration | Sales & Billing | Prefix preference மட்டும்; invoice sequencing, number collision, billing Sales-ன் பொறுப்பு. |
| `branches.branch_configuration.allowed_payment_methods` | Branches / Branch Configuration | Cash Handling, Sales | Branch-permitted tender options; actual settlement Cash/Sales-ல். |
| `branches.branch_configuration.service_mode` | Branches / Branch Configuration | Orders & Tables | Branch service-type option; order/table workflow Orders-ல். |
| `inventory.stock_balance.available_to_transfer` | Inventory / Stock Balance | Branches / Stock Transfer | Source current-branch available-stock check; foreign stock read இல்லை. |
| `branches.stock_transfer.confirm_receipt` | Branches / Stock Transfer | Inventory, Purchase, Suppliers | Receiving branch-ன் local acceptance-க்கு பிறகே Inventory posting; supplier purchasing logic duplicate இல்லை. |
| `branches.stock_transfer.receipt_discrepancy` | Branches / Stock Transfer | Returns & Refunds, Inventory | Damage/discrepancy routing; actual customer/supplier return ownership அங்கேயே. |
| `dashboard.overview.branch_sales_kpi` | Dashboard / Overview | Branches / Branch Performance | Dashboard current-branch KPI reuse; all-branch comparison இல்லை. |
| `reports.overview.branch_reports_navigation` | Reports & Analytics / Overview | Branches, Assets & Maintenance | History/analytics/asset cost insights Report ownership; current branch மட்டும். |
| `expenses.overview.branch_expense_summary` | Expenses / Overview | Branches / Branch Performance | Expenses aggregate read-only, branch-scoped. |
| `customers.overview.branch_customer_summary` | Customers / Overview | Branches (Future Integration) | Customer count/relationship இங்கு உருவாக்கப்படாது; customer data local branch மட்டும். |
| `credit.overview.branch_dues_summary` | Credit & Dues / Overview | Branches (Future Integration) | Customer/supplier dues, due reminder, settlement ஆகியவை Credit-க்கு; feature/folder இன்னும் verify செய்ய வேண்டும். |
| `assets.overview.branch_asset_health` | Assets & Maintenance / Overview | Branches (Future Integration) | Branch equipment readiness Assets owner; maintenance records Branches-ல் duplicate இல்லை. |
| `suppliers.overview.branch_supplier_status` | Suppliers / Overview | Branches (Future Integration) | Supplier profile, integrations, credits Suppliers/Credit owner; branch-only consumption. |
| `purchase.overview.branch_purchase_status` | Purchase / Overview | Branches (Future Integration) | Resale/ingredient purchasing Purchase-ன் பொறுப்பு; transfer என்பது purchase அல்ல. |

**சிறப்பு ownership குறிப்புகள்:** `branches.stock_transfer.*` என்பது transfer workflow owner; source/receiver stock movement `inventory.*` owner. `branches.staff_allocation.*` என்பது branch allocation owner; employee profile, attendance, salary மற்றும் payroll `employees.*` owner. `administration.*` licensing, device authorization, permissions, audit, centrally controlled tax/policy ஆகியவற்றின் owner. `dashboard.*` quick KPIs-க்கும் `reports.*` காலவரிசை ஆய்வு/export-க்கும் owner. `credit.*` கடன்/பாக்கி/வசூலிப்பு owner என எதிர்கால இணைப்பு; Branches-ல் due settlement இல்லை.

## ஈ. முடிவுறாத கேள்விகள் / முரண்பாடுகள்

1. மற்ற 15 module conversations-ன் முழுமையான verbatim உரைகள் மற்றும் இறுதியாக அங்கீகரிக்கப்பட்ட feature keys அனைத்தும் இந்த repository-யில் இல்லை; அவற்றின் exact canonical names `Needs Verification`.
2. `v1.0.1` target branch-இல் எந்த module folder-லுமே `Functional Expectation.md` இல்லை; வேறு conversations-ல் draft இருக்கலாம் — `Needs Verification`.
3. Admin UI-க்கு `administration` என்ற actual module id உள்ளது; பழைய `admin.*` எடுத்துக்காட்டு பொருந்துமா என்பது `Needs Verification`. இங்கு `administration.*` மட்டுமே தற்காலிக canonical proposal.
4. பல consumer rows-ல் இடம்பெறும் Dashboard/Employees/Inventory/Cash/Orders/Reports keys அதிகாரப்பூர்வ registry-யில் இன்னும் உறுதிப்படுத்தப்படவில்லை — `Needs Verification`; ஒப்புதலின்றி புதிய duplicate key deploy செய்ய வேண்டாம்.
5. Branch creation/update/deactivation-க்கு server-owned profile authority உள்ளது; POS-இலிருந்து மாற்றக் கோரிக்கை அனுப்பும் API/approval path இல்லை — `Needs Verification` மற்றும் தனி approval தேவை.
6. Device assignment/revoke, license changes, branch switching, transfer of activation போன்ற செயல்களுக்கு பாதுகாப்பான மைய workflow உறுதிப்படுத்தப்படவில்லை — `Needs Verification`.
7. Staff cap திட்ட வாரியாக தனியானது என விவாதிக்கப்பட்டாலும் Mini/Silver/Gold/Diamond exact staff allowances மற்றும் effective transfer-date rules இன்னும் final source-ல் சரிபார்க்கப்படவில்லை — `Needs Verification`.
8. Cross-branch stock transfer-க்கான addressed-message privacy, offline dispatch/receipt handoff, acknowledgements, conflicts, retries ஆகியவற்றின் உரிமை மற்றும் data contract இன்னும் approval பெறவில்லை — `Needs Verification`.
9. Branch Performance என்ற பெயர் முன்மொழியப்பட்டது; cross-branch Sales/Profit comparison மற்றும் ranking என்பது latest POS isolation விதிக்கு முரண். அவை இந்த POS scope-இல் **நிராகரிக்கப்பட்டவை**; எதிர்கால தனி App என்பது வேறு scope.
10. Branch Configuration-இல் centrally managed defaults மற்றும் offline local preference override இடையிலான precedence/ownership இன்னும் உறுதிசெய்யப்படவில்லை — `Needs Verification`.
11. Privacy lock-ஐ Dashboard-க்கு வெளியே எத்தனை உணர்வுள்ள KPIs-க்கு பயன்படுத்துவது மற்றும் exact reuse contract இன்னும் உறுதிப்படுத்தப்படவில்லை — `Needs Verification`.
12. Hosted `org_features` feature-group பட்டியலில் Credit உள்ளிட்ட 16 groups பேசப்பட்டாலும் target branch-இல் `credit/` folder மற்றும் இணைக்கப்பட்ட screen இல்லை; module key/config mapping `Needs Verification`.

**முடிவு நிலை:** இவை auto-approved implementation choices அல்ல. Branches Functional Expectation-ல் பதிவு செய்யப்பட்டவை; schema, API, permission precedence மற்றும் transfer contract தனி திட்டமிடல்/approval கட்டத்தில் மட்டுமே முடிவுசெய்யப்பட வேண்டும்.

## உ. ஆதாரங்களும் ஆய்வு எல்லையும்

### இந்த branch-இல் நேரடியாகச் சரிபார்க்கப்பட்ட files
- [`.ai/AGENT_RULES.md`](../../../.ai/AGENT_RULES.md) — ஒரு repository/branch மட்டும், reuse-first, approved files மட்டும், commit விதிகள்.
- [`.ai/PROJECT_CONTEXT.md`](../../../.ai/PROJECT_CONTEXT.md) — project history; சில ஆரம்ப status விவரங்கள் தற்போதைய code-ஐவிட பழையவை, எனவே current source முன்னுரிமை.
- [`lib/app.dart`](../../app.dart) — module routing, SQLite-driven enabled module navigation; Branches dedicated page இல்லாததற்கான சான்று.
- [`Branches.json`](../../core/database/Data%20Inject/Modules/Branches.json) — module ID `branches` மற்றும் bundled preview.
- [`app_data_provider.dart`](../../core/common/app_data_provider.dart) — `modules`, `features`, `branch.roster`, `branch.devices`, `branch.users` read paths.
- [`app_database.dart`](../../core/database/app_database.dart) — tenant/branch context மற்றும் system roster/feature reading; server-owned branch identity.
- [`database_tables.dart`](../../core/database/database_tables.dart) — தற்போதைய configuration naming-ஐப் புரிந்துகொள்ள மட்டும் பார்க்கப்பட்டது; இங்கே schema விவரங்கள் சேர்க்கப்படவில்லை.
- [`system_sync.dart`](../../core/system_sync/system_sync.dart) — central configuration மற்றும் branch roster பெறுதல்.
- [`sub_module_navigation.dart`](../../ui_kit/sub_module_navigation.dart) — shared tab behaviour.
- [`administration_page.dart`](../administration/administration_page.dart), [`license_devices_page.dart`](../administration/license_devices_page.dart), [`access_security_page.dart`](../administration/access_security_page.dart) — existing owner UI மற்றும் pending license/access actions.
- [`inventory_service.dart`](../inventory/inventory_service.dart) — current branch local stock read மற்றும் Inventory ownership.
- [`activation_service.dart`](../../activation/activation_service.dart) — device/branch activation binding.

### உரையாடல் சார்ந்த வடிவமைப்பு முடிவுகள்
- **21 நவம்பர் 2026:** “Branches Module Development” — Overview, Branch Management, Device Management, Staff Allocation, Branch Configuration, Stock Transfer, Branch Performance என்ற ஏழு தலைப்புகள்; கூடவே single-branch பாதுகாப்பு முரண்பாடு திருத்தப்பட்டது.
- **21 நவம்பர் 2026:** “Dashboard Module Overview” — POS முழுவதும் device-authorized branch மட்டும்; cross-branch dashboard/reports மற்றும் all-branches filter தடை.
- **21 நவம்பர் 2026:** “Sub Module Template” — first Overview tab, scroll-இல் selected tab தெரிவது, 5-second auto-hide மற்றும் tab title clipping சரிசெய்தல்.
- **19–21 நவம்பர் 2026:** “System Sync”, “Administration Module”, “Employee Module”, “Inventory & Stock Module”, “Reports & Analytics Module”, “Credit & Dues Module”, “Sales & Billing”, “Orders & Tables”, “Cash Handling”, “Returns & Refunds”, “Suppliers”, “Customers”, “Purchase”, “Expenses”, “Assets & Maintenance” ஆகியவற்றின் தொடர்புடைய தலைப்புகள்; முழுமையான verbatim references கிடைக்காத பகுதிகள் மேலுள்ள `Needs Verification` பட்டியலில் பதிவு செய்யப்பட்டுள்ளன.
- [Dashboard விவாதத்தில் பகிரப்பட்ட உரையாடல் இணைப்பு](https://chatgpt.com/s/t_6b012f4c23dc819195acb280e40001d0) — உள்ளடக்கம் முழுமையாக மீள் சரிபார்க்கப்படவில்லை; topic மட்டுமே ஆதாரம்.
- **Target branch tree ஆய்வு:** எந்த module-லும் `Functional Expectation.md` கிடைக்கவில்லை; இந்தக் கோப்பைத் தவிர எந்த document-உம் மாற்றப்படவில்லை.

## ஊ. இக்கோப்பின் செயல் எல்லை

இது **functional expectation documentation மட்டும்**. Flutter UI, Dart code, test, JSON, feature toggle, database, API, folder structure, hosting, பிற branch, மற்ற repository ஆகிய எதுவும் இப்பணியின் காரணமாக மாற்றப்படக்கூடாது. முன்மொழிவுகள் தனித்தனியாக அங்கீகரிக்கப்பட்ட பின்னரே implementation.
