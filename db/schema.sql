-- KOREKARA MVP。表は外から直接読めない。書くのも読むのも、下の関数だけを通す。
create table public.kk_events(
  who uuid not null, town text not null, kind text not null, item text not null default '', val int not null default 1,
  first_at timestamptz not null default now(), at timestamptz not null default now(),
  primary key(who,town,kind,item));
create index kk_events_town on public.kk_events(town,kind);
create table public.kk_answers(
  id bigint generated always as identity primary key, who uuid not null, town text not null, txt text not null,
  ok boolean, at timestamptz not null default now(), unique(who,town));
create table public.kk_admin(one boolean primary key default true check(one), hash text not null);
alter table public.kk_events enable row level security;
alter table public.kk_answers enable row level security;
alter table public.kk_admin enable row level security;
revoke all on public.kk_events, public.kk_answers, public.kk_admin from public;

-- 行動と回答を1つ記録する。before（知っていたか）は、最初の答えだけを残す
create function public.kk_rec(p_who uuid,p_town text,p_kind text,p_item text,p_val int) returns void
language plpgsql security definer set search_path='' as $$
begin
  if p_town is null or p_town !~ '^[a-z][a-z-]{1,30}$' or p_item is null or p_item !~ '^[A-Za-z0-9-]{0,24}$' or p_val is null or p_val not between 0 and 3
     or p_kind is null or p_kind not in ('visit','from','before','card','vote','interest','want','society','done','save','share','out','event') then
    raise exception 'bad input'; end if;
  if (select count(*) from public.kk_events where who=p_who)>400 then return; end if;
  insert into public.kk_events(who,town,kind,item,val) values(p_who,p_town,p_kind,p_item,p_val)
  on conflict(who,town,kind,item) do update set val=excluded.val,at=now() where kk_events.kind<>'before';
end $$;
create function public.kk_say(p_who uuid,p_town text,p_txt text) returns void
language plpgsql security definer set search_path='' as $$
begin
  if p_town is null or p_town !~ '^[a-z][a-z-]{1,30}$' or p_txt is null or length(trim(p_txt)) not between 1 and 60 then raise exception 'bad input'; end if;
  insert into public.kk_answers(who,town,txt) values(p_who,p_town,trim(p_txt))
  on conflict(who,town) do update set txt=excluded.txt,ok=null,at=now();
end $$;
-- 利用者に見せるもの：確認ずみの答えと、票の合計だけ
create function public.kk_town(p_town text) returns json
language sql stable security definer set search_path='' as $$
  select json_build_object(
    'n',(select count(*) from public.kk_events where town=p_town and kind='done'),
    'answers',coalesce((select json_agg(json_build_object('id','u'||id,'x',txt)) from (select id,txt from public.kk_answers where town=p_town and ok order by id desc limit 40) a),'[]'::json),
    'votes',coalesce((select json_object_agg(item,json_build_array(n,g)) from (select item,count(*) n,sum(val) g from public.kk_events where town=p_town and kind='vote' group by item) v),'{}'::json))
$$;
create function public.kk_forget(p_who uuid) returns void
language sql security definer set search_path='' as $$
  delete from public.kk_events where who=p_who; delete from public.kk_answers where who=p_who;
$$;
-- 運営だけ：合言葉が合ったときの集計
create function public.kk_stats(p_key text,p_town text) returns json
language plpgsql stable security definer set search_path='' as $$
begin
  if not exists(select 1 from public.kk_admin where hash=encode(sha256(convert_to(p_key,'UTF8')),'hex')) then raise exception 'wrong key'; end if;
  return (with e as (select * from public.kk_events where town=p_town), d as (select who from e where kind='done'),
    b as (select who,val from e where kind='before' and who in (select who from d)),
    i as (select who,val from e where kind='interest' and who in (select who from d)),
    w as (select who,val from e where kind='want' and who in (select who from d)),
    s as (select who,val from e where kind='society' and who in (select who from d))
  select json_build_object(
    'visit',(select count(distinct who) from e where kind='visit'),
    'start',(select count(*) from e where kind='before'),
    'done',(select count(*) from d),
    'before',(select json_build_array(count(*) filter(where val=0),count(*) filter(where val=1),count(*) filter(where val=2),count(*) filter(where val=3)) from b),
    'interest',(select json_build_array(count(*) filter(where val=0),count(*) filter(where val=1),count(*) filter(where val=2),count(*) filter(where val=3)) from i),
    'want',(select json_build_array(count(*) filter(where val=0),count(*) filter(where val=1),count(*) filter(where val=2)) from w),
    'society',(select json_build_array(count(*) filter(where val=0),count(*) filter(where val=1),count(*) filter(where val=2)) from s),
    'new_want',(select count(*) from b join w using(who) where b.val=0 and w.val=2),
    'voters',(select count(distinct who) from e where kind='vote'),
    'writers',(select count(*) from public.kk_answers where town=p_town),
    'out',(select count(distinct who) from e where kind='out'),
    'event',(select count(distinct who) from e where kind='event'),
    'save',(select count(*) from e where kind='save' and val=1),
    'share',(select count(*) from e where kind='share'),
    'cards',coalesce((select json_object_agg(item,json_build_array(n,g)) from (select item,count(*) n,sum(val) g from e where kind='card' group by item) c),'{}'::json),
    'from',coalesce((select json_object_agg(item,n) from (select item,count(*) n from e where kind='from' group by item) f),'{}'::json),
    'back',(select count(*) from (select who from public.kk_events where kind='visit' and town<>'test' group by who having count(distinct item)>1) r),
    'answers',coalesce((select json_agg(json_build_object('id',id,'x',txt,'ok',ok) order by id desc) from public.kk_answers where town=p_town),'[]'::json)));
end $$;
create function public.kk_judge(p_key text,p_id bigint,p_ok boolean) returns void
language plpgsql security definer set search_path='' as $$
begin
  if not exists(select 1 from public.kk_admin where hash=encode(sha256(convert_to(p_key,'UTF8')),'hex')) then raise exception 'wrong key'; end if;
  update public.kk_answers set ok=p_ok where id=p_id;
end $$;
revoke all on function public.kk_rec(uuid,text,text,text,int),public.kk_say(uuid,text,text),public.kk_town(text),public.kk_forget(uuid),public.kk_stats(text,text),public.kk_judge(text,bigint,boolean) from public;
do $$ begin if exists(select 1 from pg_roles where rolname='anon') then
  revoke all on public.kk_events, public.kk_answers, public.kk_admin from anon, authenticated;
  grant execute on function public.kk_rec(uuid,text,text,text,int),public.kk_say(uuid,text,text),public.kk_town(text),public.kk_forget(uuid),public.kk_stats(text,text),public.kk_judge(text,bigint,boolean) to anon;
end if; end $$;
