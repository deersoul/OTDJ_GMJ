begin;
-- The sync replaces all merchants in a transaction. Changed name, full address
-- or industry => a new merchant ID and therefore no stale phone match.
create table if not exists ontong.contact (
 merchant_id text primary key check (merchant_id ~ '^[0-9a-f]{24}$'),
 phone text not null check (phone ~ '^(042-[2-9][0-9]{2,3}-[0-9]{4}|070-[0-9]{4}-[0-9]{4}|050[2-8]-[0-9]{3,4}-[0-9]{4}|1[568][0-9]{2}-[0-9]{4})$'),
 source_id text not null check (source_id ~ '^[0-9]{7,8}$'),
 source_date date not null
);
revoke all on table ontong.contact from public, anon, authenticated;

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
 -- Only enrich full store records. Keep viewport, clusters and version checks unchanged.
 if keyword is not null or ids is not null then
   select jsonb_agg(case when c.phone is null then x.item
                         else x.item || jsonb_build_object('phone',c.phone) end order by x.ord)
   into items
   from jsonb_array_elements(items) with ordinality x(item,ord)
   left join ontong.contact c on c.merchant_id=(x.item->>'id')
     and c.source_date >= (current_date - interval '2 years')::date;
 end if;
 return meta || jsonb_build_object('items',coalesce(items,'[]'),'more',more);
end $$;
revoke all on function public.ontong_catalog(text,float8[],text[],text[],int) from public, anon, authenticated;
grant execute on function public.ontong_catalog(text,float8[],text[],text[],int) to anon, authenticated;
notify pgrst, 'reload schema';
commit;
