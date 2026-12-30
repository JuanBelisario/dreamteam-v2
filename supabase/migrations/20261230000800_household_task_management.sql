alter table public.household_tasks
 add column assignee text not null default 'shared' check(assignee in ('a','b','shared')),
 add column revision integer not null default 0,
 add column archived_at timestamptz;
drop policy tasks_member on public.household_tasks;
revoke insert on public.household_tasks from authenticated;
revoke update(done) on public.household_tasks from authenticated;
grant insert(household_id,title,due_on,assignee) on public.household_tasks to authenticated;
create policy tasks_read on public.household_tasks for select to authenticated
 using(archived_at is null and household_id in(select id from public.households));
create policy tasks_create on public.household_tasks for insert to authenticated
 with check(household_id in(select id from public.households));

create function public.change_household_task(tid uuid, expected integer, task_title text, task_due date, task_assignee text, completed boolean, remove_task boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 update public.household_tasks t
 set title=trim(task_title),due_on=task_due,assignee=task_assignee,done=completed,
 archived_at=case when remove_task then now() else null end,revision=t.revision+1
 where t.id=tid and t.revision=expected and t.archived_at is null
 and exists(select 1 from public.households h where h.id=t.household_id and auth.uid() in(h.member_a,h.member_b));
 if not found then raise exception 'task changed or unavailable'; end if;
end $$;
revoke all on function public.change_household_task(uuid,integer,text,date,text,boolean,boolean) from public,anon;
grant execute on function public.change_household_task(uuid,integer,text,date,text,boolean,boolean) to authenticated;