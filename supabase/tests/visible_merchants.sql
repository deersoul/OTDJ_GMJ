do $check$
declare
 r record; meta jsonb; b float8[]; points jsonb; data jsonb; mode text; expected int;
begin
 if has_table_privilege('anon','ontong.excluded','SELECT') or
   has_function_privilege('anon','ontong.refresh_licenses(text,boolean)','EXECUTE')
 then raise exception 'Private permissions'; end if;
 meta:=public.ontong_catalog();
 if (meta->>'total')::int<>(select count(*) from ontong.visible_merchant)
    or (meta->>'mapped')::int<>(select count(lat) from ontong.visible_merchant)
    or meta->>'licenseCheck' is null then raise exception 'Inconsistent totals'; end if;
 if exists(select 1 from ontong.visible_merchant m join ontong.excluded e on e.merchant_id=m.id)
 then raise exception 'Exclusion leak'; end if;
 for r in select distinct on (e.sector) e.sector,m.* from ontong.excluded e join ontong.merchant m
     on m.id=e.merchant_id where m.lat is not null order by e.sector,m.id
 loop
   if public.ontong_catalog(ids=>array[r.id])->'items' <> '[]'::jsonb
     or strpos(public.ontong_catalog(keyword=>r.name)::text,r.id)>0 then raise exception 'Search leak'; end if;
   b:=array[r.lat-.000001,r.lat+.000001,r.lon-.000001,r.lon+.000001];
   points:=jsonb_build_array(jsonb_build_array(r.lat,r.lon));
   select count(*) into expected from ontong.visible_merchant where lat between b[1] and b[2] and lon between b[3] and b[4];
   foreach mode in array array['viewport','street'] loop
     data:=public.ontong_map_v2(mode,box=>b);
     if (data->>'count')::int<>expected or strpos(data::text,r.id)>0 or
       (expected=0 and (coalesce(jsonb_array_length(nullif(data->'pins','null')),0)>0 or
       coalesce(jsonb_array_length(nullif(data->'items','null')),0)>0))
     then raise exception 'Pin or count leak'; end if;
   end loop;
   data:=public.ontong_map_v2('buildings',box=>b);
   if (select coalesce(sum((x->>2)::int),0) from jsonb_array_elements(nullif(data->'buildings','null')) x)<>expected
   then raise exception 'Building count mismatch'; end if;
   if strpos(public.ontong_map_v2('locations',locations=>points,preview=>points)::text,r.id)>0
     or strpos(public.ontong_catalog(box=>b)::text,r.id)>0
     or strpos(public.ontong_viewport(b)::text,r.id)>0 then raise exception 'Location leak'; end if;
 end loop;
end $check$;
