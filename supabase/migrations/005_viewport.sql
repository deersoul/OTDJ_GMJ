begin;
-- Return all pins for the current screen, independent of the list page.
create or replace function public.ontong_viewport(
 viewport float8[], groups text[] default null, page int default 0
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
 meta jsonb; items jsonb; pins jsonb; total_hits int;
 south float8:=viewport[1]; north float8:=viewport[2];
 west float8:=viewport[3]; east float8:=viewport[4];
 mid_lat float8:=(south+north)/2; mid_lon float8:=(west+east)/2;
 scale float8:=cos(radians(mid_lat));
begin
 if viewport is null or cardinality(viewport)<>4 or array_ndims(viewport)<>1
    or array_position(viewport,null) is not null
    or not (south>=-90 and north<=90 and north>south and west>=-180 and east<=180 and east>west)
    or page is null or page not between 0 and 399 or cardinality(groups)>20 then
   raise exception 'Invalid viewport';
 end if;
 select jsonb_build_object('date',source_date,'total',total,'mapped',mapped,'version',updated_at)
 into strict meta from ontong.version;

 with matches as materialized (
   select id,lat,lon, (lat-mid_lat)*(lat-mid_lat)+(lon-mid_lon)*(lon-mid_lon)*scale*scale as d
   from ontong.merchant where lat between south and north and lon between west and east
     and (coalesce(cardinality(groups),0)=0 or category=any(groups))
 ), nearest as (
   select id,d from matches order by d,id limit 500 offset (page*500)
 ), tally as (
   select count(*) n from matches
 ), cells as (
   select count(*) weight,(array_agg(id order by d,id))[1] id
   from matches where page=0 and (select n from tally)>500
   group by floor(8*(lat-south)/(north-south)),floor(8*(lon-west)/(east-west))
 )
 select (select n from tally),
   (select jsonb_agg(to_jsonb(s) - 'd' order by s.d,s.id) from (
     select id,name,address,industry,category,lat,lon,d from nearest join ontong.merchant using(id)
   ) s),
   (select jsonb_agg(to_jsonb(s)) from (
     select id,name,address,industry,category,lat,lon,weight from cells join ontong.merchant using(id)
   ) s)
 into total_hits,items,pins;
 return meta || jsonb_build_object('count',total_hits,'items',coalesce(items,'[]'),'pins',pins);
end $$;
revoke all on function public.ontong_viewport(float8[],text[],int) from public,anon,authenticated;
grant execute on function public.ontong_viewport(float8[],text[],int) to anon,authenticated;
notify pgrst, 'reload schema';
commit;
