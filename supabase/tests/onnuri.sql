-- Run after 011 against a populated test database.
do $$
declare
 box float8[]:=array[36.30,36.37,127.36,127.45]; p int; sample jsonb; expected int;
begin
 for p in 1..7 loop
   select count(*) into expected from ontong.by_payment(p)
    where lat between box[1] and box[2] and lon between box[3] and box[4];
   if expected=0 or (public.ontong_map_v3('viewport',box=>box,pay=>p)->>'count')::int<>expected
    then raise exception 'Viewport %',p; end if;
   if exists(select from ontong.by_payment(p) where ((p & 1)=1 and (bits & 1)=0)
      or (p<>1 and (p & bits & 6)=0)) then raise exception 'Invalid type %',p; end if;
 end loop;
 select public.ontong_map_v3('good',box=>box,pay=>6)->'items' into sample;
 if exists(select from jsonb_array_elements(sample) r where not (r->>7)::bool or ((r->>6)::int & 6)=0)
 then raise exception 'Good price'; end if;
 if exists(select id from ontong.by_payment(0) group by id having count(*)>1)
 then raise exception 'Duplicate'; end if;
 select public.ontong_catalog_v3(ids=>array[id])->'items'->0 into sample
 from ontong.by_payment(6) where (bits & 1)=0 limit 1;
 if sample->>'market' is null or ((sample->>'bits')::int & 1)<>0 then raise exception 'Onnuri detail'; end if;
end $$;
