# 대전 가맹점 보조 자료 운영

## 갱신 일정

| 한국 시간 | 대상 | 갱신 절차 |
| --- | --- | --- |
| 매일 04:15, 16:15 | 대전시 가맹점 | 서버가 [대전시 공개 파일](https://www.data.go.kr/data/15178402/fileData.do)의 기준일이 바뀌면 반영 |
| 매일 04:35~05:35 | 폐업 여부 | [인허가 22종](licenses.md)을 7개 그룹으로 대조 |
| 월요일 02:42 예정 | 좌표, 중복, 지정, 전화번호 | [GitHub Actions](https://github.com/deersoul/OTDJ_GMJ/actions/workflows/catalog.yml)가 원본을 대조하고 결과가 바뀌면 데이터 브랜치 갱신 |
| 매일 06:10 | 대조 결과 반영 | Supabase가 요약 해시를 비교하고 변경된 경우에만 전체 결과 검사 및 반영 |

자료 기준일은 제공 기관이 공개한 자료의 날짜입니다. 실제 변경과 반영 사이에는 제공 기관의 갱신 주기와 위 점검 일정에 따른 시차가 있습니다. 새로운 가맹점 자료를 먼저 읽으면 다음 주간 대조가 끝날 때까지 해당 ID의 보조 정보가 없을 수 있습니다.

## 대조 방법과 공개 범위

- [상가 정보](https://www.data.go.kr/data/15083033/fileData.do)의 대전 파일로 건물별 좌표와 동네 중심을 계산합니다. 동일 주소 내 좌표가 크게 흩어지면 제외합니다. 이전 좌표와 위도 또는 경도가 0.001도 이상 다르거나 최신 자료에 없으면 기존 값을 유지합니다. 역 출입구는 고정 자료입니다.
- 가맹점명·세부 업종·건물 주소가 같은 두 행에서 층과 호수를 비교합니다. 명시된 정보가 충돌하거나 복합 호수, 다른 동, 불분명한 차이가 있으면 유지합니다. 더 구체적인 행을 우선하며 원본 가맹점을 삭제하지 않습니다. 과거 ID로 조회해도 현재 대표 매장을 반환합니다. 실제 지점이 같은지 공공자료만으로 완전히 확인할 수는 없습니다.
- [착한가격업소 현황](https://www.data.go.kr/data/3045247/fileData.do)의 상호와 도로명 건물 주소가 일치하고 후보가 하나인 가맹점을 표시합니다. 전화번호는 [자치구 공개 파일 17종 및 전국주유소표준데이터](../tool/build_contacts.py)에서 공개된 사업장 번호만 대조합니다. 개인 휴대전화 번호는 제외합니다.
- [데이터 브랜치](https://github.com/deersoul/OTDJ_GMJ/tree/codex/catalog-data)에는 건물별 좌표·동네 중심, 공공 가맹점 ID 대조 결과, 공개 사업장 번호 및 출처·기준일, 점검용 SHA-256이 있습니다. 앱 이용자의 위치·검색어·즐겨찾기, 서버 인증 정보는 포함하지 않습니다. GitHub에는 DB 관리자 키를 등록하지 않습니다. 앱은 기존 Supabase 주소로만 가맹점과 지정 정보를 요청합니다.

## 검증과 복구

1. [워크플로 실행 기록](https://github.com/deersoul/OTDJ_GMJ/actions/workflows/catalog.yml)에서 build, publish를 확인합니다. 변경이 없으면 데이터 커밋이 생기지 않습니다. 공개 저장소에서 [60일간 활동이 없으면 예약 실행이 비활성화될 수 있습니다](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/disable-and-enable-workflows). 비활성화된 경우 Enable workflow 후 Run workflow로 다시 확인합니다.
2. 전용 DB에서 아래 SQL로 반영 상태를 확인합니다. 파일 개수·해시·날짜·ID·행 수 등 검증에 실패하면 새 보조 자료를 반영하지 않고 기존 자료를 유지합니다. 같은 기준일의 좌표 정정은 별도 점검이 필요합니다.
3. 원인 해결 후 워크플로를 실행합니다. 서버의 다음 예약 시간 전에 적용하려면 전용 프로젝트 SQL Editor에서 `select ontong.refresh_supplement();`를 실행합니다. 같은 해시일 때는 `unchanged`를 반환합니다. DB 운영 권한이 필요한 함수입니다.

```sql
select dates, checked_at from ontong.supplement;
select start_time, status, return_message
from cron.job_run_details
where jobid = (select jobid from cron.job where jobname='ontong-supplement')
order by start_time desc limit 5;
select public.ontong_catalog();
```

앱 테스트는 `flutter test`, 주소 대조 테스트는 `python -m unittest discover -s tool -p "test_*.py"`로 실행합니다. 운영 응답 크기·캐시 검증은 `flutter test tool/measure_catalog_test.dart`로 별도 실행합니다. 전체 자료 갱신은 독립된 작업 폴더에서 `python tool/refresh.py build/input build/feed`로 재현할 수 있습니다. Python 3.13과 requests를 사용합니다.
