create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
create table private.household_setup (
 id uuid primary key default gen_random_uuid(),
 email_a text not null unique, email_b text unique,
 user_a uuid unique references auth.users, user_b uuid unique references auth.users,
 check(email_a=lower(email_a) and email_b=lower(email_b) and email_a<>email_b)
);
create table private.history (
 household_id uuid references private.household_setup,
 source_key text not null, payload jsonb not null,
 primary key(household_id,source_key)
);
revoke all on private.household_setup,private.history from public,anon,authenticated;
create function public.join_my_household() returns text language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); mail text; h private.household_setup;
begin
 select lower(email) into mail from auth.users where id=u and email_confirmed_at is not null;
 if mail is null then return 'unverified'; end if;
 select * into h from private.household_setup where mail in (email_a,email_b) for update;
 if not found then return 'unlisted'; end if;
 if h.email_a=mail and (h.user_a is null or h.user_a=u) then h.user_a:=u;
 elsif h.email_b=mail and (h.user_b is null or h.user_b=u) then h.user_b:=u;
 else return 'unlisted'; end if;
 update private.household_setup set user_a=h.user_a,user_b=h.user_b where id=h.id;
 if h.user_a is null or h.user_b is null then return 'waiting'; end if;
 insert into public.households(id,member_a,member_b,default_a_bps)
 values(h.id,h.user_a,h.user_b,6000) on conflict(id) do nothing;
 insert into public.ledger(household_id,source_key,created_by,occurred_on,kind,payer,currency,amount_minor,category,share_a_bps,note)
 select h.id,s.source_key,case when s.payload->>'payer'='a' then h.user_a else h.user_b end,
 (s.payload->>'occurred_on')::date,s.payload->>'kind',s.payload->>'payer',s.payload->>'currency',
 (s.payload->>'amount_minor')::bigint,s.payload->>'category',(s.payload->>'share_a_bps')::integer,s.payload->>'note'
 from private.history s where s.household_id=h.id
 and not exists(select 1 from public.ledger l where l.household_id=h.id and l.source_key=s.source_key)
 on conflict(household_id,source_key) do nothing;
 return 'ready';
end $$;
revoke all on function public.join_my_household() from public,anon;
grant execute on function public.join_my_household() to authenticated;

-- Serialize writes, so two open phones cannot both settle the same balance.
revoke insert on public.ledger,public.fx_quotes from authenticated;
create function public.record_movement(hid uuid, request_id uuid, d date, who text, curr text, cents bigint,
 cat text, basis integer, rate numeric, memo text, payment boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); q uuid; due numeric;
begin
 perform 1 from public.households where id=hid and u in(member_a,member_b) and member_b is not null for update;
 if not found then raise exception 'access denied'; end if;
 if exists(select 1 from public.ledger where id=request_id and household_id=hid and created_by=u) then return request_id; end if;
 if payment then
  select round(coalesce(sum(net_a_minor),0)) into due from public.ledger_effects where household_id=hid and currency=curr;
  if (who='b' and due<cents) or (who='a' and -due<cents) then raise exception 'balance changed'; end if;
 elsif rate is not null then
  insert into public.fx_quotes(household_id,effective_on,label,ars_per_usd,created_by)
  values(hid,d,'Manual',rate,u) returning id into q;
 end if;
 insert into public.ledger(id,household_id,occurred_on,kind,payer,currency,amount_minor,share_a_bps,category,note,quote_id,created_by)
 values(request_id,hid,d,case when payment then 'settlement' else 'expense' end,who,curr,cents,basis,cat,memo,q,u);
 return request_id;
end $$;
revoke all on function public.record_movement(uuid,uuid,date,text,text,bigint,text,integer,numeric,text,boolean) from public,anon;
grant execute on function public.record_movement(uuid,uuid,date,text,text,bigint,text,integer,numeric,text,boolean) to authenticated;