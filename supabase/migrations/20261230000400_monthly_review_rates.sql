create view public.monthly_rates with (security_invoker=true) as
select distinct on (household_id,effective_on) household_id,effective_on,ars_per_usd,id
from public.fx_quotes where label='monthly'
order by household_id,effective_on,created_at desc,id desc;
revoke all on public.monthly_rates from public,anon,authenticated;
grant select on public.monthly_rates to authenticated;
create function public.save_month_rate(hid uuid,period_start date,quote numeric,expected uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare previous uuid; new_id uuid;
begin
 perform 1 from public.households where id=hid and auth.uid() in (member_a,member_b) for update;
 if not found then raise exception 'access denied'; end if;
 if extract(day from period_start)<>1 or quote not between 0.01 and 999999999 or quote<>round(quote,2) then raise exception 'invalid rate';end if;
 select id into previous from public.monthly_rates where household_id=hid and effective_on=period_start;
 if previous is distinct from expected then raise exception 'stale rate';end if;
 insert into public.fx_quotes(household_id,effective_on,label,ars_per_usd,created_by,created_at)
 values(hid,period_start,'monthly',quote,auth.uid(),clock_timestamp()) returning id into new_id;
 return new_id;
end $$;
revoke all on function public.save_month_rate(uuid,date,numeric,uuid) from public,anon;
grant execute on function public.save_month_rate(uuid,date,numeric,uuid) to authenticated;
create or replace view public.ledger_effects with (security_invoker=true) as
select l.*,
case when kind='settlement' then 0 else amount_minor end as spending_minor,
case when kind='settlement' then 0 when currency='USD' then amount_minor
 else amount_minor/coalesce(q.ars_per_usd,m.ars_per_usd) end as usd_spending_minor,
case when kind='settlement' then (case payer when 'a' then amount_minor else -amount_minor end)
 else amount_minor*((case payer when 'a' then 10000 else 0 end)-share_a_bps)/10000.0 end as net_a_minor
from public.ledger l left join public.fx_quotes q on q.id=l.quote_id and q.household_id=l.household_id
left join public.monthly_rates m on m.household_id=l.household_id and m.effective_on=date_trunc('month',l.occurred_on::timestamp)::date;