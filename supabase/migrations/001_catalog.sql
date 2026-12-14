begin;
create extension if not exists http with schema extensions;
create extension if not exists pg_cron;
create schema if not exists ontong;
revoke all on schema ontong from public, anon, authenticated;
create table if not exists ontong.building(key text primary key, lat double precision not null, lon double precision not null);
create table if not exists ontong.place(name text, address text, lat double precision, lon double precision, primary key(name,address));
create table if not exists ontong.merchant(
 id text primary key, name text not null, address text not null, industry text not null, category text not null,
 lat double precision, lon double precision,
 term text generated always as (lower(replace(name,' ',''))) stored,
 road text generated always as (lower(replace(address,' ',''))) stored
);
create index if not exists merchant_location on ontong.merchant(lat,lon) where lat is not null;
create table if not exists ontong.version(
 singleton boolean primary key default true check (singleton),
 source_date date not null, total int not null, mapped int not null,
 updated_at timestamptz not null default now(), checked_at timestamptz not null default now()
);
revoke all on all tables in schema ontong from public, anon, authenticated;
alter default privileges in schema ontong revoke execute on functions from public;
commit;
