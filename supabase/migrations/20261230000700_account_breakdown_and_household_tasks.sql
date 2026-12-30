create table public.savings_accounts (
 household_id uuid not null,
 period_start date not null,
 account text not null check(length(trim(account)) between 1 and 60),
 owner_slot text not null check(owner_slot in ('a','b')),
 balance_usd numeric(14,2) not null,
 primary key(household_id,period_start,account,owner_slot),
 foreign key(household_id,period_start) references public.savings_months(household_id,period_start)
);
alter table public.savings_accounts enable row level security;
revoke all on public.savings_accounts from public,anon,authenticated;
grant select on public.savings_accounts to authenticated;
create policy savings_accounts_read on public.savings_accounts for select to authenticated using(household_id in (select id from public.households));

create function public.save_savings_breakdown(hid uuid, period date, projected numeric, expected integer, accounts jsonb)
returns integer language plpgsql security definer set search_path='' as $$
declare total numeric; rev integer;
begin
 if jsonb_typeof(accounts) is distinct from 'array' or jsonb_array_length(accounts) not between 1 and 50 then raise exception 'invalid accounts';end if;
 select sum(round(balance_usd,2)) into total from jsonb_to_recordset(accounts) as x(balance_usd numeric);
 rev:=public.save_savings_month(hid,period,projected,total,expected);
 delete from public.savings_accounts where household_id=hid and period_start=period;
 insert into public.savings_accounts(household_id,period_start,account,owner_slot,balance_usd)
 select hid,period,trim(account),owner_slot,balance_usd
 from jsonb_to_recordset(accounts) as x(account text,owner_slot text,balance_usd numeric);
 return rev;
end $$;
revoke all on function public.save_savings_breakdown(uuid,date,numeric,integer,jsonb) from public,anon;
grant execute on function public.save_savings_breakdown(uuid,date,numeric,integer,jsonb) to authenticated;

create table public.household_tasks (
 id uuid primary key default gen_random_uuid(),
 household_id uuid not null references public.households(id),
 title text not null check(length(trim(title)) between 1 and 100),
 due_on date,
 done boolean not null default false,
 created_at timestamptz not null default now()
);
alter table public.household_tasks enable row level security;
revoke all on public.household_tasks from public,anon,authenticated;
grant select,insert on public.household_tasks to authenticated;
grant update(done) on public.household_tasks to authenticated;
create policy tasks_member on public.household_tasks for all to authenticated
 using(household_id in(select id from public.households))
 with check(household_id in(select id from public.households));