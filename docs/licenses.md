# 폐업 가맹점을 대조하는 방법

[대전시 온통대전 가맹점 자료](https://www.data.go.kr/data/15178402/fileData.do)에 [행정안전부 지방행정 인허가 자료](https://www.data.go.kr/data/15044961/fileData.do)를 대조합니다. 공공데이터포털의 석유판매업 페이지에서 **다운로드(바로가기)** 를 누르면 인허가 파일 제공 사이트가 열립니다. 왼쪽 메뉴에서 아래 업종을 고르고 지역을 **대전광역시**로 지정하면 같은 원본을 볼 수 있습니다. 각 파일의 공공데이터포털 안내에서 출처와 이용 조건을 확인할 수 있습니다.

| 대조 그룹 | 행정안전부 인허가 파일 22종 |
| --- | --- |
| 주유소 | 석유판매업 중 주유소 |
| 음식점·카페 | 일반음식점, 휴게음식점, 제과점영업 |
| 보건·의료 | 약국, 병원, 의원, 동물병원 |
| 미용 | 미용업, 이용업 |
| 생활 | 세탁업, 안경업, 목욕장업, 동물미용업 |
| 운동 | 체력단련장업, 체육도장업, 수영장업, 골프연습장업 |
| 여가·숙박 | 숙박업, 노래연습장업, 인터넷컴퓨터게임시설제공업, 당구장업 |

## 지도에서 제외하는 기준

- 같은 업종군에서 상호와 구·도로명·건물번호를 대조합니다. 공백, 영문 대소문자와 법인 표기를 정리하고 지하 건물과 지상 건물을 구분합니다. 층이나 호수가 양쪽에 있고 서로 다르면 제외하지 않습니다.
- 영업상태명과 코드가 동시에 폐업(03)이고 인허가일과 폐업일이 유효해야 합니다. 휴업, 불확실한 일치, 재개업, 같은 상호·건물의 영업 기록이 있으면 보존합니다. 영업 중인 같은 이름의 매장에 도로명주소가 없으면 판단을 보류합니다.
- 주유소의 법인명은 전체 이름이 일치하는 레코드와 끝의 ‘유소’만 잘린 15자 중복이 한 쌍이고 해당 주소에 다른 영업 중인 주유소가 없을 때만 두 건을 함께 제외합니다.
- 같은 건물에 있는 다른 매장, 지원하지 않는 업종, 인허가 파일에서 찾을 수 없는 매장은 그대로 둡니다. 행정 신고 지연, 이전, 명칭 변경 등으로 실제와 다를 수 있습니다. 개별 매장의 현재 영업이나 결제 가능 여부는 보장할 수 없습니다.

## 갱신과 복구

한국 시간 매일 04:35부터 05:35까지 10분 간격으로 7개 그룹을 대조합니다. 앱의 ‘지원 업종 전체 대조일’은 각 그룹의 마지막 성공일 중 가장 이른 날짜입니다. 대전시 가맹점 원본 기준일과 인허가 대조일은 다릅니다.

서버는 대전시 가맹점 원본과 제외 목록을 따로 보관합니다. 한 그룹이 새 자료 검증을 통과하면 그 그룹의 제외 목록 전체를 교체합니다. 재개업 등으로 조건에서 벗어난 매장은 다음 정상 대조 때 복구됩니다. 파일 형식, 행 수, 지역, 영업 건수, 제외 수 급변 등을 검사하며 실패한 그룹은 이전 결과를 유지합니다. 등록된 가맹점 상호·주소·업종이 바뀌면 새 ID에 과거 제외 결과를 물려주지 않습니다.

공개 API는 지도 핀, 건물 수량, 숫자 핀, 주변 목록, 이름·주소 검색, 즐겨찾기를 계산하기 전에 제외 목록을 반영합니다. 기기에 저장된 즐겨찾기 ID는 지우지 않습니다. 앱을 실행하거나 백그라운드에서 돌아올 때 버전이 달라지면 기존 검색 캐시를 비웁니다. 실행 중 동일한 검색의 캐시는 최대 10분입니다.

## 새 서버에 설치하기

1. 기본 마이그레이션 001~007과 원본 적재를 마친 뒤 `008_licenses.sql`을 적용합니다.
2. `ontong.license_config(project_ref)`에 전용 Supabase 프로젝트 참조값을 등록합니다. 암호학적 난수 32바이트를 16진수로 변환해 Supabase Vault의 `ontong_license_token`과 Edge Function 시크릿 `ONTONG_LICENSE_TOKEN`에 같은 값으로 보관합니다. 키는 앱과 저장소에 넣지 않습니다.
3. `supabase functions deploy ontong-licenses --no-verify-jwt --use-api`로 배포합니다. 이 함수는 앱 JWT 대신 서버가 보낸 시각과 본문 전체의 HMAC-SHA256 서명을 검증합니다. 다운로드 주소와 지역은 고정되어 있습니다. 전송하는 가맹점 정보는 공개 자료의 상호·주소, 내부 가맹점 ID, 업종 분류로 한정됩니다.
4. `select ontong.refresh_licenses('fuel', true);`로 시험합니다. 두 번째 인수를 생략하면 실제로 저장합니다. `fuel`, `food`, `medical`, `beauty`, `life`, `sport`, `leisure`를 각각 별도 트랜잭션에서 실행합니다.
5. 7개 그룹이 정상 처리되면 `009_visible_merchants.sql`로 공개 조회와 예약 작업을 연결합니다. `supabase/tests/visible_merchants.sql`로 실제 조회를 점검합니다. 이후 005~007의 RPC를 다시 설치했다면 009도 다시 적용합니다.

```sql
select sector, checked_at at time zone 'Asia/Seoul' as checked_kst, checked, counts
from ontong.license_runs order by sector;
select sector, count(*) from ontong.excluded group by sector;
select j.jobname, d.start_time, d.status, d.return_message
from cron.job_run_details d join cron.job j using(jobid)
where j.jobname like 'ontong-license-%' order by d.start_time desc limit 14;
```

로컬 규칙 테스트는 `node --test tool/licenses.test.mjs`로 실행합니다. 처리 코드는 [인허가 파일 대조](../supabase/functions/ontong-licenses/match.mjs)와 [업종 연결 및 검증](../supabase/migrations/008_licenses.sql)에서 확인할 수 있습니다.
