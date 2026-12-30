alter table public.ledger add column deleted_at timestamptz, add column revision integer not null default 0;
alter policy member_read on public.ledger using (deleted_at is null and household_id in (select id from public.households));
create or replace view public.ledger_effects with (security_invoker=true) as
SELECT l.id,
    l.household_id,
    l.occurred_on,
    l.kind,
    l.payer,
    l.currency,
    l.amount_minor,
    l.share_a_bps,
    l.category,
    l.note,
    l.quote_id,
    l.source_key,
    l.created_by,
    l.created_at,
        CASE
            WHEN l.kind = 'settlement'::text THEN 0::bigint
            ELSE l.amount_minor
        END AS spending_minor,
        CASE
            WHEN l.kind = 'settlement'::text THEN 0::numeric
            WHEN l.currency = 'USD'::text THEN l.amount_minor::numeric
            ELSE l.amount_minor::numeric / COALESCE(q.ars_per_usd, m.ars_per_usd)
        END AS usd_spending_minor,
        CASE
            WHEN l.kind = 'settlement'::text THEN
            CASE l.payer
                WHEN 'a'::text THEN l.amount_minor
                ELSE - l.amount_minor
            END::numeric
            ELSE (l.amount_minor * (
            CASE l.payer
                WHEN 'a'::text THEN 10000
                ELSE 0
            END - l.share_a_bps))::numeric / 10000.0
        END AS net_a_minor
   FROM ledger l
     LEFT JOIN fx_quotes q ON q.id = l.quote_id AND q.household_id = l.household_id
     LEFT JOIN monthly_rates m ON m.household_id = l.household_id AND m.effective_on = date_trunc('month'::text, l.occurred_on::timestamp without time zone)::date where l.deleted_at is null;

create function public.edit_expense(mid uuid, expected integer, d date, who text, curr text, cents bigint, cat text, basis integer, memo text)
returns void language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.households h join public.ledger l on l.household_id=h.id
 where l.id=mid and auth.uid() in (h.member_a,h.member_b) and l.kind='expense' for update of h;
 if not found then raise exception 'access denied'; end if;
 update public.ledger
 set occurred_on=d,payer=who,currency=curr,amount_minor=cents,category=cat,share_a_bps=basis,note=memo,
 quote_id=case when currency=curr and date_trunc('month',occurred_on)=date_trunc('month',d) then quote_id end,
 revision=revision+1
 where id=mid and revision=expected and deleted_at is null;
 if not found then raise exception 'expense changed'; end if;
end $$;

create function public.set_expense_deleted(mid uuid, expected integer, remove boolean)
returns integer language plpgsql security definer set search_path='' as $$
declare next_revision integer;
begin
 perform 1 from public.households h join public.ledger l on l.household_id=h.id
 where l.id=mid and auth.uid() in (h.member_a,h.member_b) and l.kind='expense' for update of h;
 if not found then raise exception 'access denied'; end if;
 update public.ledger set deleted_at=case when remove then now() end,revision=revision+1
 where id=mid and revision=expected and (deleted_at is null)=remove
 returning revision into next_revision;
 if not found then raise exception 'expense changed'; end if;
 return next_revision;
end $$;

revoke all on function public.edit_expense(uuid,integer,date,text,text,bigint,text,integer,text),public.set_expense_deleted(uuid,integer,boolean) from public,anon;
grant execute on function public.edit_expense(uuid,integer,date,text,text,bigint,text,integer,text),public.set_expense_deleted(uuid,integer,boolean) to authenticated;