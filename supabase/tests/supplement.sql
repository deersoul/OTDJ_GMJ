-- Read-only integration checks after migration 010.
do $test$
declare
 meta jsonb:=public.ontong_catalog(); sample record; result jsonb; box float8[];
begin
 if has_function_privilege('anon','ontong.refresh_supplement()','EXECUTE')
    or has_table_privilege('anon','ontong.duplicate','SELECT')
    or has_table_privilege('anon','ontong.good_price','SELECT')
 then raise exception 'Private access exposed'; end if;
 if not coalesce((meta->'sources') ?& array['points','good','phoneMin','phoneMax'],false)
    or (meta->>'total')::int<>(select count(*) from ontong.visible_merchant)
    or (meta->>'mapped')::int<>(select count(lat) from ontong.visible_merchant)
 then raise exception 'Metadata mismatch'; end if;
 if exists(select from ontong.visible_merchant m join ontong.active_alias a on a.alias_id=m.id)
 then raise exception 'Duplicate visible'; end if;
 select * into strict sample from ontong.active_alias limit 1;
 result:=public.ontong_catalog(ids=>array[sample.main_id,sample.alias_id]);
 if jsonb_array_length(result->'items')<>1 or result#>>'{items,0,id}' is distinct from sample.main_id
    or result#>>'{items,0,alias}' is distinct from sample.alias_id
 then raise exception 'Saved ID mismatch'; end if;
 select m.* into strict sample from ontong.visible_merchant m join ontong.good_price using(id)
 where lat is not null limit 1;
 box:=array[sample.lat-.00001,sample.lat+.00001,sample.lon-.00001,sample.lon+.00001];
 result:=public.ontong_map_v2('good',array[sample.category],box);
 if not exists(select from jsonb_array_elements(result->'items') x where x->>0=sample.id)
    or exists(select from jsonb_array_elements(result->'items') x
      where x->>2<>sample.category or (x->>3)::float8 not between box[1] and box[2]
        or (x->>4)::float8 not between box[3] and box[4])
 then raise exception 'Area or category mismatch'; end if;
 if public.ontong_catalog(ids=>array[sample.id])#>>'{items,0,good}' is distinct from 'true'
 then raise exception 'Missing badge'; end if;
end $test$;
