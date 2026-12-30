create table public.savings_months (
 household_id uuid not null references public.households(id),
 period_start date not null check (extract(day from period_start)=1),
 projected_usd numeric(14,2) check(projected_usd between 0 and 999999999999),
 actual_usd numeric(14,2) check(actual_usd between 0 and 999999999999),
 revision integer not null default 1,
 primary key(household_id,period_start),
 check(projected_usd is not null or actual_usd is not null)
);
alter table public.savings_months enable row level security;
revoke all on public.savings_months from public,anon,authenticated;
grant select on public.savings_months to authenticated;
create policy savings_read on public.savings_months for select to authenticated
 using(household_id in (select id from public.households));

create function public.save_savings_month(hid uuid, period date, projected numeric, actual numeric, expected integer)
returns integer language plpgsql security definer set search_path='' as $$
declare next_revision integer;
begin
 perform 1 from public.households where id=hid and auth.uid() in(member_a,member_b) for update;
 if not found then raise exception 'access denied'; end if;
 if expected=0 then
  insert into public.savings_months(household_id,period_start,projected_usd,actual_usd)
  values(hid,period,projected,actual) on conflict do nothing returning revision into next_revision;
 else
  update public.savings_months set projected_usd=projected,actual_usd=actual,revision=revision+1
  where household_id=hid and period_start=period and revision=expected returning revision into next_revision;
 end if;
 if next_revision is null then raise exception 'savings changed'; end if;
 return next_revision;
end $$;
revoke all on function public.save_savings_month(uuid,date,numeric,numeric,integer) from public,anon;
grant execute on function public.save_savings_month(uuid,date,numeric,numeric,integer) to authenticated;