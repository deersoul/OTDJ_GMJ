-- Apply after 009. Public RPCs keep their signatures and existing grants.
begin;
select pg_advisory_xact_lock(15178402);
create table if not exists ontong.supplement (
 singleton boolean primary key default true check(singleton),
 digest text not null,
 dates jsonb not null,
 checked_at timestamptz not null default now()
);
create table if not exists ontong.duplicate (
 alias_id text primary key, main_id text not null unique, check(alias_id<>main_id)
);
create table if not exists ontong.good_price(id text primary key);
revoke all on ontong.supplement,ontong.duplicate,ontong.good_price from public,anon,authenticated;

-- Read data only. Never execute text from the scheduled feed.
create or replace function ontong.refresh_supplement() returns text
 language plpgsql set search_path='' as $$
declare
 base constant text := 'https://raw.githubusercontent.com/deersoul/OTDJ_GMJ/codex/catalog-data/';
 digest_new text; payload text; data jsonb; days jsonb; prev jsonb;
 n int; npoints int; before_mapped int; catalog_day date;
begin
 perform pg_advisory_xact_lock(15178402);
 perform set_config('http.curlopt_timeout_ms','18000',true);
 select source_date,mapped into strict catalog_day,before_mapped from ontong.version;
 select trim(content) into strict digest_new from extensions.http_get(base||'digest.txt') where status=200;
 if digest_new is null or digest_new !~ '^[0-9a-f]{64}$' then raise exception 'Bad feed digest'; end if;
 if exists(select from ontong.supplement where digest=digest_new) then
   update ontong.supplement set checked_at=now();
   return 'unchanged';
 end if;
 select content into strict payload from extensions.http_get(base||'data.json') where status=200;
 if payload is null or octet_length(payload)>5000000 or
    encode(sha256(convert_to(payload,'UTF8')),'hex')<>digest_new then
   raise exception 'Snapshot digest mismatch';
 end if;
 data := payload::jsonb; days := data->'dates';
 select dates into prev from ontong.supplement;
 if days is null or (days->>'catalog')::date is distinct from catalog_day or
    exists(select from unnest(array['points','good','phoneMin','phoneMax']) k
      where days->>k is null or (days->>k)::date>current_date or
        (k<>'phoneMin' and (days->>k)::date<(prev->>k)::date)) or
    not coalesce(jsonb_array_length(data->'buildings') between 25000 and 60000 and
        jsonb_array_length(data->'places') between 170 and 350 and
        jsonb_array_length(data->'aliases') between 100 and 4000 and
        jsonb_array_length(data->'prices') between 150 and 2000 and
        jsonb_array_length(data->'contacts') between 2000 and 25000,false)
 then raise exception 'Stale or incomplete data'; end if;

 -- The newest building coordinates take precedence. Keep earlier addresses
 -- when the quarter's retail sample no longer includes the building.
 if prev is null or prev->>'points' is distinct from days->>'points' then
   insert into ontong.building as b(key,lat,lon)
     select r->>0,(r->>1)::float8,(r->>2)::float8
     from jsonb_array_elements(data->'buildings') r
     where r->>0 ~ '^(동구|중구|서구|유성구|대덕구)\|' and
       (r->>1)::float8 between 36.1 and 36.52 and (r->>2)::float8 between 127.2 and 127.58
     on conflict(key) do update set lat=excluded.lat,lon=excluded.lon
      where (b.lat,b.lon) is distinct from (excluded.lat,excluded.lon)
      and abs(b.lat-excluded.lat)<0.001 and abs(b.lon-excluded.lon)<0.001;
   insert into ontong.place as p(name,address,lat,lon)
     select r->>0,r->>1,(r->>2)::float8,(r->>3)::float8
     from jsonb_array_elements(data->'places') r where r->>1 like '%동네 중심'
       and (r->>2)::float8 between 36.1 and 36.52 and (r->>3)::float8 between 127.2 and 127.58
     on conflict(name,address) do update set lat=excluded.lat,lon=excluded.lon
      where (p.lat,p.lon) is distinct from (excluded.lat,excluded.lon);
   update ontong.merchant m set lat=b.lat, lon=b.lon
    from ontong.building b where
     b.key=array_to_string(regexp_match(m.address,'^대전(?:광역시)?\s*(동구|중구|서구|대덕구|유성구)\s+([^\s,(]+?(?:로|길))\s*(지하)?\s*(\d+(?:-\d+)?)(?=$|[\s,(])'),'|','')
     and (m.lat,m.lon) is distinct from (b.lat,b.lon);
 end if;
 select count(lat) into npoints from ontong.merchant;
 if npoints<before_mapped then raise exception 'Lost merchant coordinates'; end if;

 create temp table next_alias (like ontong.duplicate including all) on commit drop;
 insert into pg_temp.next_alias
   select a.id,b.id from jsonb_array_elements(data->'aliases') r
    join ontong.merchant a on a.id=r->>0
    join ontong.merchant b on b.id=r->>1 and a.name=b.name and a.industry=b.industry
      and (a.lat,a.lon) is not distinct from (b.lat,b.lon);
 get diagnostics n=row_count;
 if n<>jsonb_array_length(data->'aliases') or exists(
   select from pg_temp.next_alias x join pg_temp.next_alias y on x.main_id=y.alias_id)
 then raise exception 'Invalid alias'; end if;
 delete from ontong.duplicate d where not exists(
   select from pg_temp.next_alias a where (a.alias_id,a.main_id)=(d.alias_id,d.main_id));
 insert into ontong.duplicate select * from pg_temp.next_alias on conflict do nothing;

 create temp table next_price (like ontong.good_price including all) on commit drop;
 insert into pg_temp.next_price
 select m.id from jsonb_array_elements_text(data->'prices') r(id) join ontong.merchant m using(id);
 get diagnostics n=row_count;
 if n<>jsonb_array_length(data->'prices') or n<(select count(*)*.75 from ontong.good_price)
 then raise exception 'Invalid designation'; end if;
 delete from ontong.good_price g where not exists(select from pg_temp.next_price p where p.id=g.id);
 insert into ontong.good_price select * from pg_temp.next_price on conflict do nothing;

 create temp table next_phone (like ontong.contact including all) on commit drop;
 insert into pg_temp.next_phone
 select m.id,r->>1,r->>2,(r->>3)::date from jsonb_array_elements(data->'contacts') r
 join ontong.merchant m on m.id=r->>0 where (r->>3)::date<=current_date;
 get diagnostics n=row_count;
 if n<>jsonb_array_length(data->'contacts') or n<(select count(*)*.75 from ontong.contact)
 then raise exception 'Invalid contacts'; end if;
 delete from ontong.contact c where not exists(
   select from pg_temp.next_phone p where p.merchant_id=c.merchant_id);
 insert into ontong.contact as c select * from pg_temp.next_phone
 on conflict(merchant_id) do update set phone=excluded.phone,source_id=excluded.source_id,source_date=excluded.source_date
 where (c.phone,c.source_id,c.source_date) is distinct from (excluded.phone,excluded.source_id,excluded.source_date);
 insert into ontong.supplement(digest,dates) values(digest_new, days)
 on conflict(singleton) do update set digest=excluded.digest,dates=excluded.dates,checked_at=now();
 update ontong.version set mapped=npoints,updated_at=clock_timestamp();
 return 'updated';
end $$;
revoke all on function ontong.refresh_supplement() from public,anon,authenticated;

-- Only suppress an alias while its canonical store still exists and is visible.
create or replace view ontong.active_alias as
 select d.alias_id,d.main_id from ontong.duplicate d
 join ontong.merchant b on d.main_id=b.id
 where not exists(select from ontong.excluded e where e.merchant_id=d.main_id);
create or replace view ontong.visible_merchant as
 select m.* from ontong.merchant m
 where not exists(select from ontong.excluded e where e.merchant_id=m.id)
 and not exists(select from ontong.active_alias d where d.alias_id=m.id);
create or replace view ontong.visible_version as
 select v.source_date,(v.total-h.n-a.n)::int total,(v.mapped-h.located-a.located)::int mapped,v.updated_at,
 (select (min(checked_at) at time zone 'Asia/Seoul')::date from ontong.license_runs) as license_check
 from ontong.version v cross join (select count(*) n,count(*) filter(where mapped) located from ontong.excluded) h
 cross join (select count(*) n,count(m.lat) located from ontong.active_alias d
 join ontong.merchant m on m.id=d.alias_id
 where not exists(select from ontong.excluded e where e.merchant_id=m.id)) a;
revoke all on ontong.active_alias from public,anon,authenticated;

create or replace function ontong.price_flags(payload jsonb) returns jsonb
language sql stable set search_path='' as $$
 select case when count(*)=0 then '{}'::jsonb else jsonb_build_object('goodIds',jsonb_agg(distinct g.id)) end
 from jsonb_array_elements(coalesce(nullif(payload->'items','null'::jsonb),'[]'::jsonb)
     || coalesce(nullif(payload->'pins','null'::jsonb),'[]'::jsonb)) x
 join ontong.good_price g on g.id=x->>0
$$;
revoke all on function ontong.price_flags(jsonb) from public,anon,authenticated;

-- Use the existing map endpoint; only designated stores in the requested
-- bounding box are sent. Exact circular filtering remains on the device.
create or replace function ontong.good_area(box float8[],groups text[]) returns jsonb
language plpgsql stable set search_path='' as $$
begin
 if box is null or array_ndims(box)<>1 or cardinality(box)<>4 or array_position(box,null) is not null
    or not (box[1]>=-90 and box[2]<=90 and box[1]<box[2] and
            box[3]>=-180 and box[4]<=180 and box[3]<box[4]) then raise exception 'Invalid bounds'; end if;
 return (select jsonb_build_object('items',coalesce(jsonb_agg(jsonb_build_array(
  id,name,category,lat,lon,split_part(split_part(address,',',1),'(',1)) order by id),'[]'::jsonb))
  from ontong.good_price g join ontong.visible_merchant m using(id)
  where lat between box[1] and box[2] and lon between box[3] and box[4]
  and (cardinality(groups)=0 or category=any(groups)));
end $$;
revoke all on function ontong.good_area(float8[],text[]) from public,anon,authenticated;

do $wire$
declare proc regprocedure; def text;
begin
 foreach proc in array array[
 'public.ontong_catalog(text,float8[],text[],text[],int)'::regprocedure,
 'public.ontong_map_v2(text,text[],float8[],jsonb,int,jsonb)'::regprocedure] loop
  def:=pg_get_functiondef(proc);
  if strpos(def,'ontong.supplement')>0 or strpos(def,'ontong.good_area')>0 then continue; end if;
  if strpos(def,'ontong.visible_version;')=0 or strpos(def,'ontong.visible_merchant')=0
    then raise exception 'Unknown RPC %',proc; end if;
  if strpos(def,'if mode=''locations''')>0 then
   def:=replace(def,'if mode=''locations''','if mode=''good'' then return meta || ontong.good_area(box,groups); end if;
   if mode=''locations''');
   def:=replace(def,'return meta || result;', 'return meta || result || ontong.price_flags(result);');
   if strpos(def,'ontong.price_flags')=0 then raise exception 'Unknown map shape'; end if;
  else
   def:=replace(def,'ontong.visible_version;', 'ontong.visible_version;
    meta:=meta||jsonb_build_object(''sources'',(select dates from ontong.supplement));');
   def:=replace(def,'where id=any(ids) limit 200',
    'where id in (select coalesce(d.main_id,x.i) from unnest(ids) x(i)
                   left join ontong.active_alias d on d.alias_id=x.i) limit 200');
   def:=replace(def,'case when c.phone is null then x.item',
    'case when a.alias_id is null then ''{}''::jsonb else jsonb_build_object(''alias'',a.alias_id) end ||
     case when g.id is null then ''{}''::jsonb else jsonb_build_object(''good'',true) end ||
     case when c.phone is null then x.item');
   def:=replace(def,'''phone'',c.phone)', '''phone'',c.phone,''phoneDate'',c.source_date)');
   def:=replace(def,'left join ontong.contact c', 'left join ontong.active_alias a on a.main_id=(x.item->>''id'')
    left join ontong.good_price g on g.id=(x.item->>''id'')
    left join ontong.contact c');
   if strpos(def,'ontong.active_alias')=0 or strpos(def,'phoneDate')=0 or strpos(def,'''good'',true')=0
    then raise exception 'Unknown catalog shape'; end if;
  end if;
  execute def;
 end loop;
end $wire$;
select ontong.refresh_supplement();
-- Small digest only on unchanged days. Retry after transient network errors.
select cron.schedule('ontong-supplement','10 21 * * *','select ontong.refresh_supplement()');
notify pgrst,'reload schema';
commit;
