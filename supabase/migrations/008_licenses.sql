begin;
-- Private staging only. The application cannot call the job or see the files.
create table if not exists ontong.license_config (
 singleton bool primary key default true check(singleton),
 project_ref text not null check(project_ref ~ '^[a-z0-9]{20}$')
);
create table if not exists ontong.license_runs (
 sector text primary key,
 checked_at timestamptz not null,
 counts jsonb not null,
 checked int not null
);
create table if not exists ontong.excluded (
 merchant_id text primary key, sector text not null, source_file text not null,
 closed_on date not null, mapped boolean not null
);
create or replace view ontong.license_scope as
with eligible as (
 select id, name, address, lat is not null as mapped,
 case
 when industry='주유소' then 'fuel'
 when category in ('음식점','카페·빵집') then 'food'
 when industry='동물병원' then 'vet'
 when category='병원' then 'clinic'
 when industry='약국' then 'pharmacy'
 when category='미용' then 'beauty'
 when industry='세탁업' then 'laundry'
 when industry='안경.광학제품' then 'optical'
 when industry='사우나.목욕탕.찜질방' then 'bath'
 when industry='애완동물,용품' then 'pet'
 when industry='헬스클럽' then 'fitness'
 when industry='무술도장 등(학원)' then 'dojo'
 when industry='기타 취미.레저.스포츠' then 'pool'
 when industry='골프연습장' then 'golf'
 when industry like '%숙박업소' or industry like '호텔%' then 'lodging'
 when industry='노래방' then 'karaoke'
 when industry in ('기타 오락.휴식시설','성인오락실') then 'pc'
 when industry='당구장' then 'billiard'
end as kind from ontong.merchant
)
select *, case
 when kind in ('clinic','pharmacy','vet') then 'medical'
 when kind in ('laundry','optical','bath','pet') then 'life'
 when kind in ('fitness','dojo','pool','golf') then 'sport'
 when kind in ('lodging','karaoke','pc','billiard') then 'leisure'
 else kind end as sector
from eligible where kind is not null;
revoke all on ontong.license_scope, ontong.license_config, ontong.license_runs, ontong.excluded
 from public,anon,authenticated;

create or replace function ontong.refresh_licenses(target text, preview boolean default false)
returns jsonb language plpgsql set search_path='' as $job$
declare
 endpoint text; secret text; stamp text; body text; http_status int; reply jsonb;
 n int; hidden int; prev jsonb; expected_files int; old_total int; sources jsonb;
begin
 expected_files := case target when 'fuel' then 1 when 'food' then 3 when 'medical' then 4
   when 'beauty' then 2 when 'life' then 4 when 'sport' then 4 when 'leisure' then 4 end;
 if expected_files is null then raise exception 'Invalid group'; end if;
 if not pg_try_advisory_xact_lock(15178402) then raise exception 'Another refresh is in progress'; end if;
 select 'https://'||project_ref||'.supabase.co/functions/v1/ontong-licenses' into strict endpoint
 from ontong.license_config;
 select decrypted_secret into strict secret from vault.decrypted_secrets where name='ontong_license_token';
 -- Only public business data. No location queries, phone numbers or user data.
 create temp table license_batch on commit drop as
   select id,kind,name,address,mapped from ontong.license_scope where sector=target;
 create unique index on pg_temp.license_batch(id);
 analyze pg_temp.license_batch;
 select json_build_object('group',target,'merchants',json_agg(json_build_array(id,kind,name,address)))::text,
 count(*) into body,n from pg_temp.license_batch;
 if n < 100 then raise exception 'Missing merchant data'; end if;
 stamp := floor(extract(epoch from clock_timestamp()))::bigint::text;
 perform set_config('http.curlopt_timeout_ms','55000',true);
 select status,case when status=200 then content::jsonb end into strict http_status,reply
 from extensions.http(('POST',endpoint,array[extensions.http_header('x-time',stamp),
 extensions.http_header('x-signature',encode(extensions.hmac(stamp||'.'||body,secret,'sha256'),'hex'))],
 'application/json',body)::extensions.http_request);
 if http_status<>200 then raise exception 'License job % HTTP %',target,http_status; end if;
 if reply->>'group' is distinct from target or (reply->>'checked')::int is distinct from n
   or jsonb_typeof(reply->'matches') is distinct from 'array'
   or (select count(*) from jsonb_object_keys(reply->'counts')) <> expected_files
 then raise exception 'Invalid license response'; end if;
 select counts into prev from ontong.license_runs where sector=target;
 if exists(select from jsonb_each(prev) f where
    coalesce((reply->'counts'->f.key->>0)::int,0)<(f.value->>0)::int*.90 or
    coalesce((reply->'counts'->f.key->>1)::int,0)<(f.value->>1)::int*.80)
 then raise exception 'Incomplete license update'; end if;
 hidden := jsonb_array_length(reply->'matches');
 select count(*) into old_total from ontong.excluded where sector=target;
 if hidden>n*.23 or (prev is not null and abs(hidden-old_total)>greatest(20,old_total*.30))
 then raise exception 'Suspicious closure total % for %',hidden,target; end if;
 sources := reply->'counts';
 create temp table proposed_exclusions (like ontong.excluded including all) on commit drop;
 insert into pg_temp.proposed_exclusions
 select s.id,target,x->>2,(x->>1)::date,s.mapped from jsonb_array_elements(reply->'matches') x
 join pg_temp.license_batch s on s.id=x->>0
 where (x->>1)::date <= (now() at time zone 'Asia/Seoul')::date and sources ? (x->>2);
 if (select count(*) from pg_temp.proposed_exclusions)<>hidden then raise exception 'Invalid matches'; end if;
 if not preview then
   -- Replace the entire group, restoring reopened businesses automatically.
   if exists (select * from pg_temp.proposed_exclusions except select * from ontong.excluded where sector=target)
     or old_total<>hidden then
     delete from ontong.excluded where sector=target;
     insert into ontong.excluded select * from pg_temp.proposed_exclusions;
     update ontong.version set updated_at=clock_timestamp();
   end if;
   insert into ontong.license_runs values(target,clock_timestamp(),reply->'counts',n)
   on conflict(sector) do update set checked_at=excluded.checked_at, counts=excluded.counts, checked=excluded.checked;
 end if;
 return jsonb_build_object('sector',target,'checked',n,'excluded',hidden,'preview',preview);
end
$job$;
revoke all on function ontong.refresh_licenses(text,boolean) from public,anon,authenticated;
commit;
