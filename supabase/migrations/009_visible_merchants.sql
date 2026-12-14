begin;
select pg_advisory_xact_lock(15178402);
do $ready$
begin
 if (select count(*) from ontong.license_runs where checked_at > now()-interval '1 day')<>7
 then raise exception 'Check all seven license groups before activation'; end if;
end $ready$;

create or replace view ontong.visible_merchant as
 select m.* from ontong.merchant m where not exists
 (select 1 from ontong.excluded e where e.merchant_id=m.id);

-- The base catalog sync still counts ALL merchants and reuses stable IDs.
-- A new name, address or industry creates a new ID. Never inherit exclusions.
create or replace function ontong.prune_old_matches() returns trigger
language plpgsql set search_path='' as $$
begin
 delete from ontong.excluded e where not exists (select from ontong.merchant m where m.id=e.merchant_id);
 update ontong.excluded e set mapped=(m.lat is not null) from ontong.merchant m
 where m.id=e.merchant_id and e.mapped is distinct from (m.lat is not null);
 return new;
end $$;
revoke all on function ontong.prune_old_matches() from public,anon,authenticated;
create or replace trigger prune_old_matches after update of source_date,total,mapped on ontong.version
 for each row execute function ontong.prune_old_matches();

create or replace view ontong.visible_version as
 select v.source_date, (v.total-h.n)::int total, (v.mapped-h.located)::int mapped, v.updated_at,
 (select (min(checked_at) at time zone 'Asia/Seoul')::date from ontong.license_runs) as license_check
 from ontong.version v cross join (select count(*) n,count(*) filter(where mapped) located from ontong.excluded) h;
revoke all on ontong.visible_merchant,ontong.visible_version from public,anon,authenticated;

-- Preserve each API's argument names, security context and compact payloads.
-- All three return the same version and filter BEFORE paging / clustering.
do $activate$
declare
 proc regprocedure; definition text;
begin
 foreach proc in array array[
  'public.ontong_catalog(text,float8[],text[],text[],int)'::regprocedure,
  'public.ontong_viewport(float8[],text[],int)'::regprocedure,
  'public.ontong_map_v2(text,text[],float8[],jsonb,int,jsonb)'::regprocedure
 ] loop
  definition := pg_get_functiondef(proc);
  if strpos(definition,'ontong.visible_merchant')>0 then continue; end if;
  if strpos(definition,'ontong.merchant')=0 or strpos(definition,'ontong.version')=0
    or strpos(definition,'''version'',updated_at)')=0 then raise exception 'Unknown API %',proc; end if;
  definition:=replace(definition,'ontong.merchant','ontong.visible_merchant');
  definition:=replace(definition,'ontong.version','ontong.visible_version');
  definition:=replace(definition,'''version'',updated_at)','''version'',updated_at,''licenseCheck'',license_check)');
  execute definition;
 end loop;
end $activate$;
update ontong.version set updated_at=clock_timestamp();

-- Daily KST 04:35–05:35, staggered so large jobs do not overlap.
select cron.schedule('ontong-license-'||sector, schedule,
 format('select ontong.refresh_licenses(%L)',sector))
from (values ('fuel','35 19 * * *'),('food','45 19 * * *'),('medical','55 19 * * *'),
 ('beauty','5 20 * * *'),('life','15 20 * * *'),('sport','25 20 * * *'),('leisure','35 20 * * *')) j(sector,schedule);
notify pgrst, 'reload schema';
commit;
