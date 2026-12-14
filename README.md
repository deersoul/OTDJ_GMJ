<img src="assets/logo.png" width="78" alt="온통쓸지도 로고">

# 온통쓸지도

**대전 지역화폐 가맹점 지도**

개발자 사슴이 대전광역시 공공데이터로 만든 비공식 앱입니다. 대전광역시나 지역화폐 운영사를 대표하지 않습니다. 위치 권한 없이도 동네, 역, 가맹점명, 도로명으로 검색할 수 있습니다.

## Android 다운로드

**[온통쓸지도 v0.1.8 통합 APK 다운로드 · 122.9 MB](https://github.com/deersoul/OTDJ_GMJ/releases/download/v0.1.8/ontong-map-v0.1.8-universal.apk)**

Android 7.0 이상에서 사용할 수 있는 통합 APK입니다. ARM 32비트(`armeabi-v7a`), ARM 64비트(`arm64-v8a`), x86 64비트(`x86_64`)를 한 파일에 담았습니다. 기기별로 다른 파일을 고를 필요가 없습니다. 지도와 가맹점 검색에는 인터넷 연결이 필요합니다.

주유소·음식점·병의원 등 대전 지역 인허가 자료 22종을 매일 대조합니다. 폐업이 확인된 가맹점은 지도 핀과 숫자 집계, 검색 결과, 즐겨찾기 목록에서 제외합니다. 앱과 데이터 화면에서 최근 대조일을 확인할 수 있습니다.

**v0.1.5~v0.1.7 사용자**는 기존 앱을 삭제하지 않고 이 APK를 열어 업데이트하세요.

**v0.1.4 이하 사용자**는 앱 서명 키가 달라 기존 앱을 삭제한 후 설치해야 합니다. 삭제하면 즐겨찾기와 최근 검색어가 사라질 수 있으니 필요한 목록을 먼저 기록해 두세요.

[릴리스 정보](https://github.com/deersoul/OTDJ_GMJ/releases/tag/v0.1.8) · [전체 버전](https://github.com/deersoul/OTDJ_GMJ/releases)

<details>
<summary>설치 파일 확인</summary>

- 파일명 `ontong-map-v0.1.8-universal.apk`
- 패키지 `kr.ontongmap.ontong_map`
- SHA-256 `73c81f7de6a536511a1d3b2b87af08917c38720a62c3adbde35a6631175aa7db`

</details>

## 사용 방법

처음 실행하면 위치 권한을 한 번 요청합니다. 허용하면 앱을 새로 열 때마다 현재 위치를 지도 중앙에 표시합니다. 권한을 거부했거나 위치를 확인할 수 없으면 대전 시청역에서 시작합니다. 거부한 뒤에는 앱을 열 때 다시 묻지 않습니다. 현재 위치로 이동하려면 검색창 오른쪽의 위치 아이콘이나 그 아래 ‘내위치’ 글자를 누르세요.

1. ‘내 위치 주변 검색’ 또는 ‘시청역 주변 검색’을 누르거나 원하는 동네를 검색합니다. 검색 결과에서 동네나 역, 위치가 확인된 매장을 선택하면 해당 위치로 이동하며 주변 가맹점을 바로 조회합니다.
2. 주유소, 음식점, 약국 등 업종을 선택하면 보고 있는 화면을 바로 조회합니다. 이후 지도를 옮기거나 확대·축소하면 기존 검색 결과가 유지됩니다. 지도 위의 **‘이 지역 재검색’**을 누르면 새 화면에 맞춰 핀과 목록이 바뀝니다. 첫 검색 전에는 ‘이 지역 검색’으로 표시됩니다.
3. 숫자 핀을 누르면 지도가 확대됩니다. 매장 핀이나 목록을 누르면 해당 위치와 상세 정보를 함께 볼 수 있습니다.
4. v0.1.3부터 매장 상세 화면에 공개 전화번호가 있으면 ‘전화하기’를 눌러 전화 앱에서 번호를 확인한 후 직접 발신할 수 있습니다. 번호가 없으면 ‘네이버에서 업체 정보 보기’로 매장 상호와 주소를 검색합니다. 검색 결과에 같은 이름의 다른 지점이 있을 수 있으니 주소를 확인하세요.

<img src="market/screenshots/01-pin-names.png" width="245" alt="거리순 목록과 지도 위 상호"> <img src="market/screenshots/02-categories.png" width="245" alt="여러 업종 선택"> <img src="market/screenshots/04-search-area.png" width="245" alt="이 지역 재검색">

## 소스에서 실행하기

앱 이름은 온통쓸지도이며 스토어 등록용 이름은 ‘온통쓸지도 - 대전 지역화폐 가맹점 지도’입니다. [스토어 소개문](market/store-listing-ko.txt)과 [마켓 이미지](market/)를 별도로 관리합니다. 운영 및 정보 수정 문의는 [개발자 사슴](mailto:deersoul6662@naver.com)에게 보내 주세요.

현재 소스의 최소 지원 버전은 Android 7.0(API 24)이며, 대상 SDK와 컴파일 SDK는 모두 API 36입니다.

Flutter 3.32.5 / Dart 3.8.1에서 개발했습니다. Android 빌드는 JDK 17, Android SDK 36, NDK 27.0.12077973을 사용합니다.

로컬 인증 설정은 Git에서 제외했습니다. 네이버 클라우드 Maps에서 Dynamic Map을 선택하고 Android 패키지 `kr.ontongmap.ontong_map` 또는 iOS 번들 `kr.ontongmap.ontongMap`을 등록합니다.

`assets/config/maps.local.json`에 발급받은 Client ID를 넣습니다. 빌드 인수 `--dart-define=NAVER_MAP_CLIENT_ID=...`로도 설정할 수 있습니다.

```json
{"NAVER_MAP_CLIENT_ID":"발급받은 Client ID"}
```

가맹점 검색에는 [서버 갱신](#서버-갱신) 절차로 구성한 Supabase 프로젝트의 공개 키를 사용합니다. 아래 형식으로 `assets/config/supabase.local.json`을 만듭니다. 관리자 키와 DB 비밀번호는 앱에 넣지 않습니다.

```json
{"SUPABASE_URL":"https://<project-ref>.supabase.co","SUPABASE_PUBLISHABLE_KEY":"sb_publishable_..."}
```

설정을 마친 후 프로젝트 루트에서 실행합니다.

```sh
flutter pub get
flutter test
flutter run
```

### Android 서명 및 디자인

개발 중에는 `flutter run`을 사용합니다. 릴리스는 앱 전용 업로드 키를 사용합니다. 로컬 전용 `android/key.properties` 파일에서 `storeType`, `storeFile`, `keyAlias`, `storePassword`, `keyPassword`를 읽으며 키 파일 경로의 기준은 android 폴더입니다. 키와 설정, 비밀번호 사본은 공개 저장소와 마켓 등록 자료에 넣지 않습니다. 과거 디버그 서명 APK와 새 서명 APK는 서로 덮어 설치할 수 없습니다. 기존 앱을 삭제하면 기기 안의 즐겨찾기와 최근 검색어도 삭제될 수 있습니다.

배포용 통합 APK는 서명 설정을 마친 뒤 다음 명령으로 만듭니다. 출력 파일은 `build/app/outputs/flutter-apk/app-release.apk`입니다.

```sh
flutter build apk --release --target-platform android-arm,android-arm64,android-x64
```

지도 핀과 가게 차양을 조합한 자체 아이콘은 `tool/render_brand_test.dart`에서 그립니다. 가로 홍보 이미지의 글꼴은 [네이버 나눔스퀘어 ExtraBold](https://hangeul.naver.com/font)입니다. 재생성하려면 시스템에 설치한 해당 글꼴의 경로를 `ONTONG_FONT`로 지정하고 `flutter test tool/render_brand_test.dart`를 실행합니다. 글꼴 파일은 앱에 포함하지 않습니다.

## 검색과 저장

앱 실행 및 포그라운드 복귀 시 `POST /rest/v1/rpc/ontong_catalog`에 빈 객체를 보내 서버 기준일·인허가 대조일·버전·건수만 확인합니다. 가맹점 전체 DB를 APK에 넣지 않습니다. 예전 테스트 앱이 복사한 읽기 전용 DB는 최초 실행 시 제거합니다. 위치 확인만으로는 가맹점 목록을 요청하지 않습니다. 앱은 기기에 최근 검색어 6개, 즐겨찾기 ID, 권한을 요청한 적이 있는지만 저장합니다. 현재 위치 좌표는 파일에 저장하지 않습니다.

- 검색어 입력 후 350ms가 지나면 장소 최대 8건과 가맹점 최대 80건을 조회합니다. 위치가 확인되지 않은 매장도 포함합니다.
- 같은 요청은 10분 동안 최대 32개까지 메모리에서 재사용합니다. 진행 중인 같은 요청은 합치고, 서버 버전이 바뀌면 기존 결과를 비웁니다. 앱을 닫아 프로세스가 끝나면 캐시도 사라집니다. 실행·복귀 시 버전 조회는 항상 서버에 요청합니다.
- 지도 이동이나 확대·축소만으로는 Supabase에 가맹점을 요청하지 않습니다. 이미 받은 핀을 화면에 맞게 다시 묶어 표시합니다. 지역 검색 버튼을 누르거나 업종을 바꾸면 현재 지도의 화면 범위로 조회합니다. 서버는 40건의 목록 요약과 전체 화면의 핀을 함께 돌려줍니다. 넓은 지역에서는 셀별 대표 좌표와 가맹점 수를, 확대된 지역을 조회하면 개별 상호를 표시합니다.
- 반경 검색에서는 0.001도 단위로 넓힌 경계와 업종을 보내 건물별 위치와 건수를 받습니다. 휴대폰에서 정확한 반경으로 거르고 가까운 순으로 정렬합니다. 이 중 40건에 해당하는 건물 좌표와 지도에 단독 표시할 건물 좌표만 다시 보내 목록 요약과 핀을 받습니다. 숫자 핀을 누르면 확대가 끝난 뒤 해당 영역의 개별 상호를 조회합니다.
- 목록의 ‘가맹점 더 보기’를 누르면 다음 40건을 조회합니다. 전체 주소와 세부 업종은 핀이나 행을 눌렀을 때 ID로 조회합니다. 이름 검색이나 즐겨찾기 조회로 이미 받은 상세는 그대로 사용합니다.
- 즐겨찾기는 열 때 ID로 최신 상세를 다시 조회합니다. 가맹점의 이름·주소·업종이 바뀌면 ID가 달라질 수 있습니다.
- 네이버지도는 배경지도를 담당합니다. 매장 행이나 단일 핀을 누르면 앱에서 해당 건물로 이동하고 정보를 표시합니다. 가맹점 검색에는 네트워크가 필요합니다. 같은 좌표의 매장은 핀을 눌러 목록을 확인합니다.

## 폐업 가맹점 자동 제외

매일 한국 시간 04:35~05:35에 행정안전부 인허가 자료와 상호·업종·주소를 대조합니다. 지도에 표시할 개수와 목록을 계산하기 전에 폐업이 확인된 가맹점을 제외합니다. 같은 건물의 다른 매장이나 휴업·재개업 기록, 일치 여부가 불분명한 가맹점은 유지합니다. 미지원 업종과 행정 신고 지연으로 실제와 차이가 날 수 있습니다.

2026년 12월 14일 첫 대조에서는 원본 87,355건 중 지원 업종 46,676건을 검사하고, 중복 표기를 포함한 5,587건을 제외했습니다. 전체 검색 가능 가맹점은 81,768건, 좌표가 있는 가맹점은 68,372건이었습니다. 현재 수치는 앱과 데이터 화면에서 확인할 수 있습니다.

[인허가 자료 22종과 대조 기준, 서버 설정](docs/licenses.md)

## 데이터

- [대전광역시 온통대전 가맹점 정보](https://www.data.go.kr/data/15178402/fileData.do) 2026-11-06 기준 89,850행
- [소상공인시장진흥공단 상가(상권)정보](https://www.data.go.kr/data/15083033/fileData.do)의 [대전 2025-06 공개 사본](https://huggingface.co/datasets/ginipick/market/tree/a6aed20732aa75f3d5cbf6ab43277c826e372473)을 건물 좌표 대조에 사용했습니다.
- [대전교통공사 엘리베이터 위치정보](https://www.data.go.kr/data/15043922/fileData.do)의 대전역, 시청역, 현충원역 출입구를 장소 검색에 포함했습니다. 동네 검색은 해당 동의 상가 좌표 중앙값을 사용합니다.

가맹점명·주소·업종 기준 중복 정리 후 폐업 필터 적용 전 원본은 87,355건이며 도로명·구·건물번호가 일치하는 73,269건에 건물 단위 좌표가 있습니다. 좌표가 없는 매장도 이름과 주소로 검색됩니다. 매장 상세 화면의 사용 가능 안내는 대전시 가맹점 자료 기준입니다. 폐업과 이전이 늦게 반영될 수 있습니다.

앱의 ‘앱과 데이터 → 공공데이터 출처와 이용 조건’에서 원본 링크와 자료별 이용 조건을 확인할 수 있습니다. 가맹점·건물·역 자료와 대전 5개 자치구가 제공한 파일 17개은 포털에 이용허락범위 제한 없음으로 표시됩니다. 전국주유소표준데이터는 포털 메타데이터에 개별 이용허락 유형이 표시되지 않아 [공공데이터포털 이용정책](https://www.data.go.kr/ugs/selectPortalPolicyView.do)과 각 기관의 원자료 조건을 확인해야 합니다. 이 조건은 상표나 배경지도의 사용 권한을 포함하지 않습니다.

### 매장 전화번호

온통대전 가맹점 파일은 전화번호를 제공하지 않습니다. [전국주유소표준데이터](https://www.data.go.kr/data/15129441/standard.do)와 대전 5개 자치구가 공개한 의료기관, 약국, 음식점, 미용업 등 [공공데이터포털](https://www.data.go.kr/) 파일을 대조했습니다. 자료별 식별번호와 사용 열은 [전화번호 대조 도구](tool/build_contacts.py)의 `FILES`와 `FUEL`에 있습니다.

상호(공백과 대소문자 제외), 구, 도로명, 건물번호가 일치하는 가맹점이 하나일 때만 번호를 사용합니다. 층·호수가 서로 다르거나 번호가 여러 개면 표시하지 않습니다. 개인 휴대전화는 제외하고 042, 070, 일부 050 및 전국 대표번호 형식만 사용합니다. 기준일이 2년을 넘긴 번호는 조회에서 제외합니다. 실제 번호는 변경되었을 수 있습니다.

상세 정보가 포함된 기존 이름 검색과 ID 조회 응답에만 번호를 추가합니다. 전화번호부를 앱에 저장하지 않습니다. 네이버 검색은 사용자가 버튼을 눌렀을 때 매장 주소와 이름을 외부로 전달합니다. GPS 좌표는 검색 링크에 포함하지 않습니다.

## 서버 갱신

별도 Supabase 프로젝트에서 [마이그레이션 SQL](supabase/migrations)을 번호 순서대로 실행합니다. 첫 번째 SQL 실행 후 아래 순서대로 건물 좌표를 먼저 등록합니다.

- `supabase/migrations/001_catalog.sql`이 공개 API에서 접근할 수 없는 스키마를 만듭니다. 좌표 자료를 바꿀 때 UTF-8 CSV 두 파일로 다음을 실행한 후 생성한 SQL 묶음을 이 프로젝트에 적용합니다. SQLite 파일은 PC에서 좌표를 준비하고 대조할 때만 사용합니다.

```sh
python tool/build_catalog.py merchants.csv daejeon_stores.csv build/server.db
python tool/seed_points.py build/server.db build/seed
```

- `002_sync.sql` 설치 후 초기 적재는 `select ontong.sync();`입니다. 좌표 또는 분류 규칙 변경 후 동일 날짜 자료도 다시 대조하려면 `select ontong.sync(true);`를 실행합니다.
- `003_search.sql`이 조회만 가능한 RPC를 공개합니다. 원본 다운로드와 수정 권한은 앱에 부여하지 않습니다.
- `004_schedule.sql`은 pg_cron에 한국 시간 매일 04:15, 16:15 갱신을 등록합니다. PC가 꺼져도 동작합니다. 서버는 공공데이터포털의 [메타데이터](https://www.data.go.kr/catalog/15178402/fileData.json)를 확인하고 새 기준일인 경우에만 포털의 공개 파일 내려받기 절차로 CSV를 가져옵니다. 서비스키를 쓰는 OpenAPI가 아닙니다.
- `005_viewport.sql`은 화면 경계와 업종에 따라 전체 집계와 목록을 함께 조회하는 API입니다.
- `006_map_v2.sql`은 0.1.1부터 사용하는 `ontong_map_v2`를 추가합니다. 기존 앱의 RPC는 유지합니다. 새 앱에서도 버전과 이름 검색, ID 조회에는 `ontong_catalog`를 사용합니다.
- `007_contacts.sql`은 비공개 연락처 테이블과 조회 기능을 추가합니다. 기존 가맹점 자동 갱신과 별도로 전화번호 자료는 아래 절차로 갱신합니다.
- `008_licenses.sql`과 `009_visible_merchants.sql`은 인허가 대조와 지도·검색 결과 필터를 적용합니다. 두 파일 사이에 [서버 설정과 최초 대조](docs/licenses.md)가 필요합니다.
- 공개 파일 페이지나 다운로드 양식이 바뀌거나 다중 행 CSV, 비정상 행 수, 대폭 줄어든 좌표 대조율이 감지되면 갱신이 실패하고 기존 버전은 유지됩니다. 같은 기준일의 수정이나 새 좌표 자료는 별도 재처리가 필요합니다. 서버에서 최신 기준일을 반영하면 앱을 다시 설치할 필요가 없습니다.

```sql
select * from ontong.version;
select start_time, status, return_message from cron.job_run_details
where jobid = (select jobid from cron.job where jobname='ontong-catalog-sync')
order by start_time desc limit 10;
```

### 전화번호 자료 갱신

Python 3.11 이상과 requests를 사용합니다. 서버와 같은 버전의 가맹점 자료로 만든 `build/server.db`가 필요합니다. 아래 명령은 공공자료를 받아 대조한 후 SQL 파일을 생성합니다.

```sh
python tool/test_contacts.py
python tool/build_contacts.py build/server.db build/phones --download
```

자료별 건수를 검토하고 전용 Supabase에서 `build/phones/contacts.sql`을 실행합니다. 가맹점 ID가 서버와 다르거나 전화번호 건수가 기존의 75% 미만이면 트랜잭션이 취소됩니다. 매장명·주소·업종이 바뀌어 ID가 변경되면 다음 대조까지 네이버 검색을 제공합니다. 원본과 생성된 SQL은 Git에 올리지 않습니다.

## 전송량 확인

`flutter test`로 테스트용 응답에 대한 페이지 분할과 캐시 동작을 확인합니다. `flutter test --no-pub --reporter expanded tool/measure_catalog_test.dart`는 실제 프로젝트에 소량의 읽기 요청을 보냅니다. HTTP 헤더를 제외한 gzip 응답 본문 크기를 출력하므로 Supabase 대시보드의 과금 집계와는 차이가 있을 수 있습니다.
