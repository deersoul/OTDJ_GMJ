-- Read-only, additive RPC. v3 stays available to previously installed clients.
-- A single grid cell along each edge may be clipped on the device. Do not
-- combine different coordinates there. Later pages need only the list.
begin;
create function public.ontong_view_v4(
  mode text, box float8[], groups text[] default '{}', pay int default 1,
  skip_rows int default 0
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  s float8:=box[1]; n float8:=box[2]; w float8:=box[3]; e float8:=box[4];
  lat0 float8:=(s+n)/2; lon0 float8:=(w+e)/2;
  scale float8:=cos(radians(lat0));
  answer jsonb;
begin
  if mode is null or mode not in ('street','viewport') or pay is null or pay not between 1 and 7
     or skip_rows is null or skip_rows not between 0 and 200000
     or groups is null or cardinality(groups)>20 or pg_column_size(groups)>4000
     or box is null or array_ndims(box)<>1 or cardinality(box)<>4 or array_lower(box,1)<>1
     or array_position(box,null) is not null
     or not(s>=-90 and n<=90 and n>s and w>=-180 and e<=180 and e>w)
     or exists(select from unnest(box) b where abs(b*1000-round(b*1000))>0.000001)
    then raise exception 'Invalid grid request'; end if;

  with matches as materialized (
    select id,name,category,address,lat,lon,bits,good,
      (lat-lat0)^2+((lon-lon0)*scale)^2 d,
      lat<s+0.001 or lat>n-0.001 or lon<w+0.001 or lon>e-0.001 as edge
    from ontong.by_payment(pay)
    where lat between s and n and lon between w and e
      and (cardinality(groups)=0 or category=any(groups))
  ), nearest as (
    select * from matches order by d,id limit 40 offset skip_rows
  ), tally as (select count(*) nrows from matches),
  cells as (
    select count(*) weight,(array_agg(id order by d,id))[1] id
    from matches where skip_rows=0 and (select nrows from tally)>40
    group by case when (select nrows from tally)<=case when mode='street' then 1200 else 160 end then id end,
      case when edge then lat end,case when edge then lon end,
      floor(8*(lat-s)/(n-s)),floor(8*(lon-w)/(e-w))
  )
  select jsonb_build_object(
    'count',(select nrows from tally),
    'items',(select jsonb_agg(jsonb_build_array(id,name,category,lat,lon,
       split_part(split_part(address,',',1),'(',1),bits,good) order by d,id) from nearest),
    'pins',(select jsonb_agg(case when weight>1 then jsonb_build_array(lat,lon,weight)
       else jsonb_build_array(id,name,category,lat,lon,'',bits,good) end)
       from cells join matches using(id))
  ) into answer;
  return ontong.payment_meta() || answer;
end $$;
revoke all on function public.ontong_view_v4(text,float8[],text[],int,int) from public,anon,authenticated;
grant execute on function public.ontong_view_v4(text,float8[],text[],int,int) to anon,authenticated;
notify pgrst,'reload schema';
commit;
