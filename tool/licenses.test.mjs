import test from 'node:test';
import assert from 'node:assert/strict';
import {matcher, readFile, feeds} from '../supabase/functions/ontong-licenses/match.mjs';

const road = '대전 서구 샘플로224, 101호 (둔산동)';
const addr = '대전광역시 서구 샘플로 224, 101호';
const store = ['a', 'food', '예시 카페', road];
const today = '2026-12-14';
const closure = ['food','rest_cafes','예시카페',addr,'03','폐업','2026-12-01','2019-01-01'];
test('공개 자료 22종을 구분하고 같은 건물의 다른 업체는 유지한다', () => {
  assert.equal(Object.values(feeds).flatMap(Object.keys).length,22);
  const m = matcher([store,['b','food','예시식당',road],['c','pharmacy','예시카페',road]],today);
  m.accept(...closure);
  assert.deepEqual(m.result(),[['a','2026-12-01','rest_cafes']]);
});
test('휴업, 미래 날짜, 재개업, 다른 건물, 다른 호실과 불완전한 자료를 제외 근거로 쓰지 않는다', () => {
  for (const [idx,value] of [[4,'02'],[5,'휴업'],[6,''],[6,'2026-02-30'],[6,'2027-01-01'],
    [7,'2026-12-10'],[8,'2026-12-02'],[3,addr.replace('224','224-1')],[3,addr.replace('101호','102호')],
    [3,'대전 서구 둔산동'],[3,addr.replace('서구','중구')]]) {
    const m = matcher([store],today);
    const row = [...closure];
    row[idx] = value;
    m.accept(...row);
    assert.deepEqual(m.result(),[]);
  }
});
test('재등록과 주소가 불명확한 영업 기록은 파일 처리 순서에 관계없이 보존한다', () => {
  for (const address of [addr,'']) for (const reverse of [false,true]) {
    const m = matcher([store],today);
    const rows = [closure,['food','bakeries','예시 카페',address,'01','영업/정상','','2026-12-05']];
    for(const row of reverse ? rows.reverse() : rows) m.accept(...row);
    assert.deepEqual(m.result(),[]);
  }
  const m = matcher([store,['b',...store.slice(1)]],today);
  m.accept(...closure);
  assert.deepEqual(m.result(),[]);
});
test('석유판매업은 주유소와 확정된 법인명 절단 중복만 숨긴다', () => {
  const full = '가나다라마(주)예시동네길주유소';
  const alias = full.replace('(주)','주식회사').slice(0,-2);
  assert.equal(alias.length,15);
  const pair = [['a','fuel',full,road],['b','fuel',alias,road]];
  const closed = ['fuel','oil_retailers',full,addr,'03','폐업','2026-01-26','2000-10-20','','주유소'];
  const m = matcher(pair,today);
  m.accept(...closed);
  assert.equal(m.result().length,2);
  m.accept('fuel','oil_retailers',full,addr,'01','영업/정상','','2026-02-14','','주유소');
  assert.deepEqual(m.result(),[]);
  const single = matcher(pair.slice(1),today);
  single.accept(...closed);
  assert.deepEqual(single.result(),[]);
});
test('잘못된 CSV와 오류 응답은 전체 대조 실패로 처리한다', async () => {
  for(const response of [new Response('error',{status:500}),
    new Response('invalid,csv\n',{headers:{'Content-Type':'text/csv'}})]) {
    await assert.rejects(readFile(response,1,()=>{}));
  }
});
