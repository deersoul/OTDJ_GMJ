begin;
select pg_advisory_xact_lock(15178402);
create table if not exists ontong.onnuri (
 sid text primary key, name text not null, address text not null, category text not null,
 industry text not null, market text not null, flags int not null check(flags in (2,4,6)),
 mid text unique, lat float8, lon float8, good boolean not null
);
create index if not exists onnuri_location on ontong.onnuri(lat,lon) where mid is null;
create table if not exists ontong.onnuri_run (
 singleton boolean primary key default true check(singleton), digest text not null,
 source_day date not null, points_day date not null, checked_at timestamptz not null default now()
);
revoke all on ontong.onnuri,ontong.onnuri_run from public,anon,authenticated;

create or replace function ontong.refresh_onnuri() returns text language plpgsql set search_path='' as $$
declare
 base constant text := 'https://raw.githubusercontent.com/deersoul/OTDJ_GMJ/codex/catalog-data/';
 hash text; body text; data jsonb; d date; pts date; n int; linked int; located int;
begin
 perform pg_advisory_xact_lock(15178402);
 perform set_config('http.curlopt_timeout_ms','18000',true);
 select (dates->>'points')::date into strict pts from ontong.supplement;
 select trim(content) into strict hash from extensions.http_get(base||'onnuri.sha256') where status=200;
 if hash is null or hash !~ '^[0-9a-f]{64}$' then raise exception 'Invalid digest'; end if;
 if exists(select from ontong.onnuri_run where digest=hash and points_day=pts) then
   update ontong.onnuri_run set checked_at=now();
   return 'unchanged';
 end if;
 select content into strict body from extensions.http_get(base||'onnuri.json') where status=200;
 if body is null or octet_length(body)>5000000 or encode(sha256(convert_to(body,'UTF8')),'hex')<>hash
 then raise exception 'Invalid Onnuri data'; end if;
 data:=body::jsonb;
 d:=(data#>>'{dates,onnuri}')::date;
 if d is null or d>current_date or d<(select source_day from ontong.onnuri_run)
 or (data#>>'{dates,catalog}')::date is distinct from (select source_date from ontong.version)
 or data#>>'{dates,good}' is distinct from (select dates->>'good' from ontong.supplement)
 then raise exception 'Incompatible public data dates'; end if;
 create temporary table next_onnuri (like ontong.onnuri including all) on commit drop;
 insert into pg_temp.next_onnuri
 select r->>0,r->>1,r->>2,r->>3,r->>4,r->>5,(r->>6)::int,r->>7,b.lat,b.lon,(r->>9)::bool
 from jsonb_array_elements(data->'rows') r left join ontong.building b on b.key=r->>8
 where (r->>0) ~ '^o[0-9a-f]{24}$' and length(r->>1) between 1 and 200 and length(r->>2) between 1 and 500;
 select count(*), count(m.id), count(coalesce(m.lat,o.lat)) into n,linked,located
 from pg_temp.next_onnuri o left join ontong.merchant m on m.id=o.mid;
 if n not between 7000 and 35000 or n<>jsonb_array_length(data->'rows') or
    linked<4000 or linked<>(select count(mid) from pg_temp.next_onnuri)
    or located<n*0.70 or n<(select count(*)*0.85 from ontong.onnuri)
 then raise exception 'Abnormal Onnuri coverage %, %, %',n,linked,located; end if;
 delete from ontong.onnuri o where not exists(select from pg_temp.next_onnuri t where t.sid=o.sid and t=o);
 insert into ontong.onnuri select * from pg_temp.next_onnuri on conflict(sid) do nothing;
 insert into ontong.onnuri_run(digest,source_day,points_day) values(hash,d,pts)
 on conflict(singleton) do update set digest=excluded.digest,source_day=excluded.source_day,
    points_day=excluded.points_day,checked_at=now();
 update ontong.version set updated_at=clock_timestamp();
 return 'updated';
end $$;
revoke all on function ontong.refresh_onnuri() from public,anon,authenticated;

-- 1 requires local currency. 2 paper / 4 digital are alternatives. Zero is for saved IDs.
create or replace function ontong.by_payment(pay int)
returns table(id text,name text,address text,industry text,category text,lat float8,lon float8,
 bits int,market text,good boolean,term text,road text)
language sql stable set search_path='' as $$
 select m.id,m.name,m.address,m.industry,m.category,m.lat,m.lon,
   1+coalesce(o.flags,0),o.market,g.id is not null,m.term,m.road
 from ontong.visible_merchant m left join ontong.onnuri o on o.mid=m.id
 left join ontong.good_price g on g.id=m.id
 where pay in (0,1) or (o.flags & pay)>0
 union all
 select o.sid,o.name,o.address,o.industry,o.category,o.lat,o.lon,o.flags,o.market,o.good,
   lower(replace(o.name,' ','')),lower(replace(o.address,' ',''))
 from ontong.onnuri o
 where o.mid is null and (pay & 1)=0 and (pay=0 or (o.flags & pay)>0)
$$;
revoke all on function ontong.by_payment(int) from public,anon,authenticated;

create or replace function ontong.payment_meta() returns jsonb language sql stable set search_path='' as $$
 select jsonb_build_object('date',source_date,'total',total,'mapped',mapped,'version',updated_at,
 'licenseCheck',license_check,'sources',(select dates from ontong.supplement)||
 jsonb_build_object('onnuri',(select source_day from ontong.onnuri_run))) from ontong.visible_version
$$;
revoke all on function ontong.payment_meta() from public,anon,authenticated;

create or replace function public.ontong_catalog_v3(keyword text default null,ids text[] default null,pay int default 1)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
 meta jsonb:=ontong.payment_meta(); result jsonb; q text:=lower(replace(keyword,' ',''));
begin
 if pay is null or pay not between 1 and 7 or cardinality(ids)>200 or pg_column_size(ids)>16000
 or length(keyword)>100 then raise exception 'Invalid search'; end if;
 if ids is null and coalesce(q,'')='' then return meta; end if;
 with requested as (
   select coalesce(a.main_id,o.mid,i) id from unnest(ids) i
   left join ontong.active_alias a on a.alias_id=i left join ontong.onnuri o on o.sid=i
 ), hits as materialized (
   select * from ontong.by_payment(case when ids is null then pay else 0 end) s
   where case when ids is not null then id in (select id from requested)
     else strpos(term,q)>0 or strpos(road,q)>0 or strpos(lower(replace(market,' ','')),q)>0 end
   order by case when term=q then 0 when strpos(term,q)=1 then 1 when strpos(term,q)>0 then 2 else 3 end,
   term,address,id limit case when ids is null then 80 else 200 end
 ), items as (
   select jsonb_strip_nulls((to_jsonb(h)-'term'-'road')||jsonb_build_object('alias',a.alias_id,
    'phone',c.phone,'phoneDate',c.source_date)) item from hits h
   left join ontong.active_alias a on a.main_id=h.id left join ontong.contact c on c.merchant_id=h.id
   union all
   (select to_jsonb(p) from ontong.place p where ids is null and strpos(lower(replace(p.name,' ','')),q)>0
    order by length(p.name),p.name limit 12)
 )
 select jsonb_agg(item) into result from items;
 return meta || jsonb_build_object('items',coalesce(result,'[]'::jsonb));
end $$;
revoke all on function public.ontong_catalog_v3(text,text[],int) from public,anon,authenticated;
grant execute on function public.ontong_catalog_v3(text,text[],int) to anon,authenticated;
-- The old RPCs stay available for installed versions. Only public read access.
create or replace function public.ontong_map_v3(
  mode text, groups text[] default '{}', box float8[] default null,
  locations jsonb default null, skip_rows int default 0, preview jsonb default '[]', pay int default 1
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
 meta jsonb; result jsonb; south float8:=box[1]; north float8:=box[2];
 west float8:=box[3]; east float8:=box[4];
 mid_lat float8:=(south+north)/2; mid_lon float8:=(west+east)/2;
 scale float8:=cos(radians(mid_lat));
begin
 if pay is null or pay not between 1 and 7 or skip_rows is null or skip_rows not between 0 and 200000 or groups is null
    or cardinality(groups)>20 or pg_column_size(groups)>4000 then
   raise exception 'Invalid search';
 end if;
 meta:=ontong.payment_meta();
 if mode='locations' then
   if locations is null or jsonb_array_length(locations)>40 or preview is null
      or jsonb_array_length(preview)>144 then raise exception 'Too many buildings'; end if;
   -- Coordinates are ordered on the phone. Pagination can split a building.
   with points as (
     select p,ord,false pin from jsonb_array_elements(locations) with ordinality q(p,ord)
     union all
     select p,ord,true pin from jsonb_array_elements(preview) with ordinality q(p,ord)
   ), matches as materialized (
     select ord,pin,id,name,category,lat,lon,address,bits,good
     from points join ontong.by_payment(pay) on lat=(p->>0)::float8 and lon=(p->>1)::float8
     where cardinality(groups)=0 or category=any(groups)
   ), entries as (
     select * from matches where not pin order by ord,id limit 40 offset skip_rows
   ), singles as (
     select distinct on(ord) * from matches where pin order by ord,id
   )
   select jsonb_build_object(
     'items',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,split_part(split_part(address,',',1),'(',1),bits,good) order by ord,id) from entries),
     'pins',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,'',bits,good)) from singles)
   ) into result;
   return meta || result;
 end if;
 if box is null or cardinality(box)<>4 or array_ndims(box)<>1 or array_position(box,null) is not null
    or not(south>=-90 and north<=90 and north>south and west>=-180 and east<=180 and east>west)
    then raise exception 'Invalid bounds'; end if;
 if mode='good' then
   select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,split_part(split_part(address,',',1),'(',1),bits,good) order by id) into result
   from ontong.by_payment(pay) where good and lat between south and north and lon between west and east
   and (cardinality(groups)=0 or category=any(groups));
   return meta || jsonb_build_object('items',coalesce(result,'[]'::jsonb));
 end if;
 if mode='buildings' then
   if north-south>0.08 or east-west>0.09 then raise exception 'Invalid radius'; end if;
   select jsonb_agg(jsonb_build_array(lat,lon,n) order by lat,lon) into result from (
     select lat,lon,count(*) n from ontong.by_payment(pay)
     where lat between south and north and lon between west and east
       and (cardinality(groups)=0 or category=any(groups))
     group by lat,lon
   ) b;
   return meta || jsonb_build_object('buildings',result);
 end if;
 if mode is null or mode not in ('viewport','street') then raise exception 'Invalid mode'; end if;
 with matches as materialized (
   select id,lat,lon,name,address,category,bits,good,(lat-mid_lat)*(lat-mid_lat)+(lon-mid_lon)*(lon-mid_lon)*scale*scale d
   from ontong.by_payment(pay) where lat between south and north and lon between west and east
     and (cardinality(groups)=0 or category=any(groups))
 ), nearest as (
   select * from matches order by d,id limit 40 offset skip_rows
 ), tally as (
   select count(*) n from matches
 ), cells as (
   select count(*) weight,(array_agg(id order by d,id))[1] id
   from matches where skip_rows=0 and (select n from tally)>40
   group by case when (select n from tally)<=case when mode='street' then 1200 else 160 end then id end,
     floor(8*(lat-south)/(north-south)),floor(8*(lon-west)/(east-west))
 )
 select jsonb_build_object(
   'count',(select n from tally),
   'items',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,split_part(split_part(address,',',1),'(',1),bits,good) order by d,id)
     from nearest),
   'pins',(select jsonb_agg(case when weight>1 then jsonb_build_array(lat,lon,weight)
     else jsonb_build_array(id,name,category,lat,lon,'',bits,good) end)
     from cells join matches using(id))
 ) into result;
 return meta || result;
end $$;
revoke all on function public.ontong_map_v3(text,text[],float8[],jsonb,int,jsonb,int) from public,anon,authenticated;
grant execute on function public.ontong_map_v3(text,text[],float8[],jsonb,int,jsonb,int) to anon,authenticated;
select ontong.refresh_onnuri();
select cron.schedule('ontong-onnuri','20 21 * * *','select ontong.refresh_onnuri()');
notify pgrst,'reload schema';
commit;
