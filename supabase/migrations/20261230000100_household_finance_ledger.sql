-- Two-person households. Membership is provisioned separately after consent.
create table public.households (
 id uuid primary key default gen_random_uuid(),
 member_a uuid not null references auth.users(id),
 member_b uuid references auth.users(id),
 default_a_bps integer not null default 5000 check(default_a_bps between 0 and 10000),
 check(member_a <> member_b)
);
alter table public.households enable row level security;
revoke all on public.households from anon, authenticated, public;
grant select on public.households to authenticated;
create policy household_read on public.households for select to authenticated
 using ((select auth.uid()) in (member_a,member_b));

-- Each quote is a new version. The ledger references the exact version selected.
create table public.fx_quotes (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households,
 effective_on date not null,
 label text not null check(length(trim(label)) between 1 and 60),
 ars_per_usd numeric(16,6) not null check(ars_per_usd>0 and ars_per_usd<'Infinity'::numeric),
 created_by uuid not null default auth.uid() references auth.users,
 created_at timestamptz not null default now(),
 unique(household_id,id)
);
create table public.ledger (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households,
 occurred_on date not null,
 kind text not null check(kind in ('expense','settlement')),
 payer text not null check(payer in ('a','b')),
 currency text not null check(currency in ('ARS','USD')),
 amount_minor bigint not null check(amount_minor between 1 and 100000000000),
 share_a_bps integer check(share_a_bps between 0 and 10000),
 category text,
 note text,
 quote_id uuid,
 source_key text,
 created_by uuid not null default auth.uid() references auth.users,
 created_at timestamptz not null default now(),
 unique(household_id,source_key),
 foreign key(household_id,quote_id) references public.fx_quotes(household_id,id),
 check((kind='expense' and share_a_bps is not null and nullif(trim(category),'') is not null)
    or (kind='settlement' and share_a_bps is null and category is null and quote_id is null)),
 check(currency='ARS' or quote_id is null)
);
create index ledger_history on public.ledger(household_id,currency,occurred_on);
create index quote_history on public.fx_quotes(household_id,effective_on);
alter table public.fx_quotes enable row level security;
revoke all on public.fx_quotes from anon, authenticated, public;
grant select,insert on public.fx_quotes to authenticated;
create policy member_read on public.fx_quotes for select to authenticated
 using (household_id in (select id from public.households));
create policy member_insert on public.fx_quotes for insert to authenticated
 with check (created_by=(select auth.uid()) and household_id in
 (select id from public.households where member_b is not null));
alter table public.ledger enable row level security;
revoke all on public.ledger from anon, authenticated, public;
grant select,insert on public.ledger to authenticated;
create policy member_read on public.ledger for select to authenticated
 using (household_id in (select id from public.households));
create policy member_insert on public.ledger for insert to authenticated
 with check (created_by=(select auth.uid()) and household_id in
 (select id from public.households where member_b is not null));

-- Positive means member B owes member A. Only round after summing balances.
create view public.ledger_effects with (security_invoker=true) as
 select l.*,
 case when kind='settlement' then 0 else amount_minor end as spending_minor,
 case when kind='settlement' then 0 when currency='USD' then amount_minor
      else amount_minor / q.ars_per_usd end as usd_spending_minor,
 case when kind='settlement' then (case payer when 'a' then amount_minor else -amount_minor end)
 else amount_minor * ((case payer when 'a' then 10000 else 0 end)-share_a_bps)/10000.0 end as net_a_minor
 from public.ledger l left join public.fx_quotes q on q.id=l.quote_id and q.household_id=l.household_id;
revoke all on public.ledger_effects from public,anon,authenticated;
grant select on public.ledger_effects to authenticated;