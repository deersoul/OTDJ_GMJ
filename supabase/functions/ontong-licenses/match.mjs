// Only compare businesses in compatible licensing classes. Each minimum is a
// conservative lower bound on the historical Daejeon file, not on closures.
export const feeds = {
  fuel: {oil_retailers: ['fuel', 750]},
  food: {general_restaurants: ['food', 55000], rest_cafes: ['food', 14500], bakeries: ['food', 2000]},
  medical: {pharmacies: ['pharmacy', 1450], hospitals: ['clinic', 215],
    clinics: ['clinic', 3000], animal_hospitals: ['vet', 215]},
  beauty: {beauty_salons: ['beauty', 12000], barber_shops: ['beauty', 1400]},
  life: {laundries: ['laundry', 1750], optical_shops: ['optical', 470],
    public_baths: ['bath', 330], pet_grooming: ['pet', 390]},
  sport: {fitness_centers: ['fitness', 700], martial_arts_dojo: ['dojo', 865],
    swimming_pools: ['pool', 48], golf_practice_ranges: ['golf', 415]},
  leisure: {lodgings: ['lodging', 1250], karaoke_rooms: ['karaoke', 1750],
    pc_bangs: ['pc', 1750], billiard_halls: ['billiard', 1400]},
};

function nameKey(text) {
  return text.normalize('NFKC').toLowerCase().replace(/\s+/g, '').replace(/\(주\)/g, '주식회사');
}

function location(text) {
  const m = text.match(/^대전(?:광역시)?\s*(동구|중구|서구|대덕구|유성구)\s+([^\s,(]+?(?:로|길))\s*(지하)?\s*(\d+(?:-\d+)?)(?=$|[\s,(])/);
  if (!m) return null;
  const rest = text.slice(m[0].length);
  return {
    road: m.slice(1).join('|'),
    floor: rest.match(/(?:지하\s*)?\d+\s*층/)?.[0].replace(/\s/g, ''),
    unit: rest.match(/(?:[A-Za-z가-힣]-?)?\d+(?:-\d+)?\s*호/)?.[0].replace(/\s/g, ''),
  };
}

function dateOK(value, today) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value) || value > today) return false;
  const d = new Date(value);
  return Number.isFinite(+d) && d.toISOString().slice(0, 10) === value;
}

// One physical line per record. Reject a truncated line or changed format
// instead of letting it discard an active permit that would veto a closure.
function fields(line) {
  if (!line.includes('"')) return line.split(',');
  const result = [];
  const pattern = /(?:"((?:[^"]|"")*)"|([^",]*))(?:,|$)/y;
  while (true) {
    const m = pattern.exec(line);
    if (!m) throw Error('malformed CSV');
    result.push(m[1] === undefined ? m[2] : m[1].replaceAll('""', '"'));
    if (!m[0].endsWith(',')) return result;
  }
}

export async function readFile(response, minimum, visit) {
  if (!response.ok || !response.body || !response.headers.get('content-type')?.includes('csv')) throw Error('download failed');
  const decoder = new TextDecoder('euc-kr', {fatal: true});
  let tail = '', columns, size, count = 0, opened = 0;
  const districts = new Set();
  for await (const chunk of response.body) {
    const lines = (tail + decoder.decode(chunk, {stream: true})).split('\n');
    tail = lines.pop();
    if (tail.length > 32768) throw Error('invalid line length');
    for (let line of lines) {
      if (line.endsWith('\r')) line = line.slice(0, -1);
      if (!line) continue;
      const row = fields(line);
      if (!columns) {
        size = row.length;
        columns = ['개방자치단체코드','사업장명','도로명주소','영업상태코드','영업상태명',
          '폐업일자','인허가일자','재개업일자','업태구분명'].map(k => row.indexOf(k));
        if (columns.slice(0,7).includes(-1)) throw Error('missing columns');
        continue;
      }
      const [org,n,a,c,s,d,p,r,t] = columns;
      if (row.length !== size || !/^(36[4-8]|630)0000$/.test(row[org])) throw Error('unexpected region or record');
      districts.add(row[org]);
      count++;
      if (row[c] === '01') opened++;
      visit(row[n],row[a],row[c],row[s],row[d],row[p],row[r],row[t]);
    }
  }
  if (tail + decoder.decode() || count < minimum || opened < count * .06 ||
      !['3640000','3650000','3660000','3670000','3680000'].every(d => districts.has(d))) throw Error('incomplete file');
  return [count, opened];
}

export function matcher(merchants, today) {
  const byKey = new Map(), fuel = new Map();
  for (const [id, kind, name, address] of merchants) {
    const addr = location(address), key = nameKey(name);
    if (!addr || !key || key.includes('�')) continue;
    const k = kind + '|' + key + '|' + addr.road;
    const entry = {id, key, addr};
    if (!byKey.has(k)) byKey.set(k, []);
    byKey.get(k).push(entry);
    if (kind === 'fuel') {
      if (!fuel.has(addr.road)) fuel.set(addr.road, []);
      fuel.get(addr.road).push(entry);
    }
  }
  const blocked = new Set(), candidates = new Map(), activeFuel = new Set();
  const uncertain = new Set();
  function accept(kind, file, name, address, code, state, closed, issued, reopened, type) {
    const addr = location(address);
    const key = nameKey(name);
    if (!addr) {
      if (code !== '03' || state !== '폐업') uncertain.add(kind + '|' + key);
      return;
    }
    const k = kind + '|' + key + '|' + addr.road;
    const rows = byKey.get(k);
    const valid = code === '03' && state === '폐업' && dateOK(closed, today)
      && dateOK(issued, today) && issued <= closed
      && (!reopened || (dateOK(reopened, today) && reopened < closed));
    if (kind === 'fuel' && !valid && type === '주유소') activeFuel.add(addr.road);
    if (!rows) return;
    if (!valid || (kind === 'fuel' && type !== '주유소')) {
      blocked.add(k);
      return;
    }
    if (rows.length !== 1) return;
    const store = rows[0];
    for (const part of ['floor','unit']) {
      if (addr[part] && store.addr[part] && addr[part] !== store.addr[part]) return;
    }
    if (!candidates.has(k) || candidates.get(k).closed < closed)
      candidates.set(k, {kind, store, closed, file});
  }
  function result() {
    const output = new Map();
    for (const [k, {kind, store, closed, file}] of candidates) {
      if (blocked.has(k) || uncertain.has(kind + '|' + store.key)) continue;
      output.set(store.id, [store.id, closed, file]);
      // The card file also contains a 15-character copy of some corporate
      // fuel names. Require the full exact match, only one possible pair,
      // a truncated 주유소 suffix and no live station at the same address.
      if (kind !== 'fuel' || activeFuel.has(store.addr.road)) continue;
      const entries = fuel.get(store.addr.road);
      if (entries.length !== 2 || !store.key.includes('주식회사')) continue;
      const other = entries.find(e => e.id !== store.id);
      if (other && other.key.length === 15 && store.key === other.key + '유소' && other.key.endsWith('주')
          && !uncertain.has('fuel|' + other.key)
          && !blocked.has('fuel|' + other.key + '|' + store.addr.road))
        output.set(other.id, [other.id, closed, file]);
    }
    return [...output.values()];
  }
  return {accept, result};
}

export async function run(group, merchants, today, download) {
  const m = matcher(merchants, today);
  const counts = {};
  for (const [file, [kind, minimum]] of Object.entries(feeds[group])) {
    counts[file] = await readFile(await download(file), minimum,
      (...args) => m.accept(kind, file, ...args));
  }
  return {group, counts, checked: merchants.length, matches: m.result()};
}
