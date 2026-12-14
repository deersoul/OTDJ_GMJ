begin;
create or replace function public.ontong_catalog(
  keyword text default null, box float8[] default null, groups text[] default null,
  ids text[] default null, page int default 0
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  meta jsonb; items jsonb; q text; more boolean := false;
begin
 select jsonb_build_object('date',source_date,'total',total,'mapped',mapped,'version',updated_at)
 into strict meta from ontong.version;
 if num_nonnulls(keyword,box,ids)=0 then return meta; end if;
 if num_nonnulls(keyword,box,ids)<>1 or page is null or page not between 0 and 199 then
   raise exception 'Invalid search';
 end if;
 if keyword is not null then
   q := lower(regexp_replace(keyword,'\s+','','g'));
   if length(q) not between 1 and 100 then raise exception 'Invalid keyword'; end if;
   select coalesce(jsonb_agg(to_jsonb(p)),'[]') into items from (
     select name,address,lat,lon from ontong.place where strpos(name,q)>0
     order by name<>q, length(name),name,address limit 8
   ) p;
   select items || coalesce(jsonb_agg(to_jsonb(s)),'[]') into items from (
     select id,name,address,industry,category,lat,lon from ontong.merchant
     where strpos(term,q)>0 or strpos(road,q)>0
     order by term<>q, not starts_with(term,q),lat is null,name,address,id limit 80
   ) s;
 elsif ids is not null then
   if cardinality(ids)>200 then raise exception 'Too many ids'; end if;
   select jsonb_agg(to_jsonb(s)) into items from (
     select id,name,address,industry,category,lat,lon from ontong.merchant where id=any(ids) limit 200
   ) s;
 else
   if array_ndims(box)<>1 or cardinality(box)<>4 or array_position(box,null) is not null
     or box[2]-box[1] not between 0 and 0.15 or box[4]-box[3] not between 0 and 0.15
     or cardinality(groups)>20 then raise exception 'Invalid search area'; end if;
   select jsonb_agg(to_jsonb(s)) into items from (
     select id,name,address,industry,category,lat,lon from ontong.merchant
     where lat between box[1] and box[2] and lon between box[3] and box[4]
       and (coalesce(cardinality(groups),0)=0 or category=any(groups))
     order by lat,lon,id limit 1001 offset (1000*page)
   ) s;
   if jsonb_array_length(items)>1000 then items:=items-1000; more:=true; end if;
 end if;
 return meta || jsonb_build_object('items',coalesce(items,'[]'),'more',more);
end $$;
revoke all on function public.ontong_catalog(text,float8[],text[],text[],int) from public, anon, authenticated;
grant execute on function public.ontong_catalog(text,float8[],text[],text[],int) to anon, authenticated;
notify pgrst, 'reload schema';
commit;
