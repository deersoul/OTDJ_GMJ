begin;
-- The old RPCs stay available for installed versions. Only public read access.
create or replace function public.ontong_map_v2(
  mode text, groups text[] default '{}', box float8[] default null,
  locations jsonb default null, skip_rows int default 0, preview jsonb default '[]'
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
 meta jsonb; result jsonb; south float8:=box[1]; north float8:=box[2];
 west float8:=box[3]; east float8:=box[4];
 mid_lat float8:=(south+north)/2; mid_lon float8:=(west+east)/2;
 scale float8:=cos(radians(mid_lat));
begin
 if skip_rows is null or skip_rows not between 0 and 200000 or groups is null
    or cardinality(groups)>20 or pg_column_size(groups)>4000 then
   raise exception 'Invalid search';
 end if;
 select jsonb_build_object('date',source_date,'total',total,'mapped',mapped,'version',updated_at)
 into strict meta from ontong.version;
 if mode='locations' then
   if locations is null or jsonb_array_length(locations)>40 or preview is null
      or jsonb_array_length(preview)>144 then raise exception 'Too many buildings'; end if;
   -- Coordinates are ordered on the phone. Pagination can split a building.
   with points as (
     select p,ord,false pin from jsonb_array_elements(locations) with ordinality q(p,ord)
     union all
     select p,ord,true pin from jsonb_array_elements(preview) with ordinality q(p,ord)
   ), matches as materialized (
     select ord,pin,id,name,category,lat,lon,address
     from points join ontong.merchant on lat=(p->>0)::float8 and lon=(p->>1)::float8
     where cardinality(groups)=0 or category=any(groups)
   ), entries as (
     select * from matches where not pin order by ord,id limit 40 offset skip_rows
   ), singles as (
     select distinct on(ord) * from matches where pin order by ord,id
   )
   select jsonb_build_object(
     'items',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,split_part(split_part(address,',',1),'(',1)) order by ord,id) from entries),
     'pins',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon)) from singles)
   ) into result;
   return meta || result;
 end if;
 if box is null or cardinality(box)<>4 or array_ndims(box)<>1 or array_position(box,null) is not null
    or not(south>=-90 and north<=90 and north>south and west>=-180 and east<=180 and east>west)
    then raise exception 'Invalid bounds'; end if;
 if mode='buildings' then
   if north-south>0.08 or east-west>0.09 then raise exception 'Invalid radius'; end if;
   select jsonb_agg(jsonb_build_array(lat,lon,n) order by lat,lon) into result from (
     select lat,lon,count(*) n from ontong.merchant
     where lat between south and north and lon between west and east
       and (cardinality(groups)=0 or category=any(groups))
     group by lat,lon
   ) b;
   return meta || jsonb_build_object('buildings',result);
 end if;
 if mode is null or mode not in ('viewport','street') then raise exception 'Invalid mode'; end if;
 with matches as materialized (
   select id,lat,lon,(lat-mid_lat)*(lat-mid_lat)+(lon-mid_lon)*(lon-mid_lon)*scale*scale d
   from ontong.merchant where lat between south and north and lon between west and east
     and (cardinality(groups)=0 or category=any(groups))
 ), nearest as (
   select id,d from matches order by d,id limit 40 offset skip_rows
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
   'items',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,split_part(split_part(address,',',1),'(',1)) order by d,id)
     from nearest join ontong.merchant using(id)),
   'pins',(select jsonb_agg(case when weight>1 then jsonb_build_array(lat,lon,weight)
     else jsonb_build_array(id,name,category,lat,lon) end)
     from cells join ontong.merchant using(id))
 ) into result;
 return meta || result;
end $$;
revoke all on function public.ontong_map_v2(text,text[],float8[],jsonb,int,jsonb) from public,anon,authenticated;
grant execute on function public.ontong_map_v2(text,text[],float8[],jsonb,int,jsonb) to anon,authenticated;
notify pgrst,'reload schema';
commit;
