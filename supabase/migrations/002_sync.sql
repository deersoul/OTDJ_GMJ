begin;
create or replace function ontong.clean(field text) returns text
language sql immutable strict set search_path='' as $$
 select trim(regexp_replace(replace(trim(both '"' from field),'""','"'),'\s+',' ','g'))
$$;

create or replace function ontong.category(industry text) returns text
language sql immutable strict set search_path='' as $$
 select case
 when industry ~ '커피|제과|아이스크림' then '카페·빵집'
 when industry ~ '음식점|치킨|중식|일식|서양식|패스트푸드|뷔페|주점' then '음식점'
 when industry ~ '편의점|슈퍼마켓|대형할인점|대형 할인점' then '편의점·마트'
 when industry ~ '약국|한약방' then '약국'
 when industry ~ '내과|병원|의원|치과|외과|안과|소아과|산부인과|이비인후과|피부과|신경정신과' then '병원'
 when industry ~ '학원|교습|학교|유치원|교육' then '교육'
 when industry ~ '미용실|이발소|체형미' then '미용'
 when industry like '%주유소%' then '주유소'
 when industry like '%충전소%' then '충전소'
 else '기타' end
$$;

-- Run as the cron owner. The app has no write or download privileges.
create or replace function ontong.sync(force_reload boolean default false)
returns text language plpgsql set search_path='' as $sync$
declare
 meta jsonb; info jsonb; fid text; attachment text; v date; previous ontong.version;
 raw text; expected integer; n integer; m integer;
begin
 if not pg_try_advisory_xact_lock(15178402) then return 'busy'; end if;
 perform set_config('http.curlopt_timeout_ms','35000',true);
 select content::jsonb into strict meta from extensions.http_get('https://www.data.go.kr/catalog/15178402/fileData.json') where status=200;
 v := substring(meta->>'alternateName' from '_([0-9]{8})$')::date;
 if v is null or v>current_date+1 then raise exception 'Invalid source date'; end if;
 select * into previous from ontong.version;
 if v < previous.source_date then raise exception 'Source older than active version'; end if;
 if v = previous.source_date and not force_reload then
   update ontong.version set checked_at=now();
   return 'unchanged';
 end if;
 select substring(content from 'fn_fileDataDown\(''15178402'',\s*''(uddi:[a-f0-9-]+)''') into strict fid
 from extensions.http_get('https://www.data.go.kr/data/15178402/fileData.do') where status=200;
 if fid is null then raise exception 'No public file id'; end if;
 select content::jsonb into info from extensions.http((
 'POST','https://www.data.go.kr/tcs/dss/selectFileDataDownload.do',
 array[extensions.http_header('X-Requested-With','XMLHttpRequest'),
       extensions.http_header('Referer','https://www.data.go.kr/data/15178402/fileData.do')],
 'application/x-www-form-urlencoded',
 'publicDataDetailPk='||replace(fid,':','%3A')||'&publicDataPk=15178402&atchFileId=&fileDetailSn=1&publicDataTyCode=PR0051'
 )::extensions.http_request);
 attachment := info->>'atchFileId';
 expected := (info#>>'{dataSetFileDetailInfo,atchFileCo}')::int;
 if (info->>'status') is distinct from 'true' or attachment is null or attachment !~ '^FILE_[0-9]+$'
    or (info->>'fileDetailSn') is distinct from '1'
    or (info#>>'{dataSetFileDetailInfo,dataNm}') is distinct from (meta->>'alternateName')
    or expected is null or expected not between 50000 and 200000 then
   raise exception 'File metadata mismatch';
 end if;
 select replace(content,chr(13),'') into strict raw from extensions.http_get(
   'https://www.data.go.kr/cmm/cmm/fileDownload.do?atchFileId='||attachment||'&fileDetailSn=1') where status=200;
 if ltrim(split_part(raw,chr(10),1),chr(65279)) <> '가맹점명,주소,업종명' then raise exception 'Unsupported CSV header'; end if;

 -- The portal exports one quoted CSV record per line. Reject malformed or multiline records.
 create temp table source_rows(name text not null check(name<>''), address text not null check(address<>''),industry text not null check(industry<>'')) on commit drop;
 insert into pg_temp.source_rows
 with fields as materialized (
   select regexp_match(line,'^("(?:[^"]|"")*"|[^",]*),("(?:[^"]|"")*"|[^",]*),("(?:[^"]|"")*"|[^",]*)$') f
   from string_to_table(raw,chr(10)) with ordinality r(line,i) where i>1 and line<>''
 )
 select ontong.clean(f[1]),ontong.clean(f[2]),ontong.clean(f[3]) from fields;
 get diagnostics n = row_count;
 if n<>expected then raise exception 'CSV row count mismatch % vs %',n,expected; end if;
 -- MVCC keeps the old snapshot visible to readers until this transaction commits.
 delete from ontong.merchant;
 insert into ontong.merchant(id,name,address,industry,category,lat,lon)
 with normalized as materialized (
   select distinct name,address,industry from pg_temp.source_rows
 ), keyed as materialized (
   select *, regexp_match(address,'^대전(?:광역시)?\s*(동구|중구|서구|대덕구|유성구)\s+([^\s,(]+?(?:로|길))\s*(지하)?\s*(\d+(?:-\d+)?)(?=$|[\s,(])') k
   from normalized
 )
 select left(encode(sha256(convert_to(name,'UTF8')||'\x00'::bytea||convert_to(address,'UTF8')||'\x00'::bytea||convert_to(industry,'UTF8')),'hex'),24),
   name,address,industry,ontong.category(industry),lat,lon
 from keyed left join ontong.building b on b.key=array_to_string(k,'|','');
 select count(*),count(lat) into n,m from ontong.merchant;
 if n < expected*.75 or m < n*.65 or n < previous.total*.75 or m < previous.mapped*.75 then
    raise exception 'Suspect catalog: % unique, % mapped',n,m;
 end if;
 insert into ontong.version(source_date,total,mapped) values(v,n,m)
 on conflict(singleton) do update set source_date=v,total=n,mapped=m,updated_at=now(),checked_at=now();
 analyze ontong.merchant;
 return format('%s: %s unique, %s mapped',v,n,m);
end
$sync$;
revoke all on all functions in schema ontong from public, anon, authenticated;
commit;
