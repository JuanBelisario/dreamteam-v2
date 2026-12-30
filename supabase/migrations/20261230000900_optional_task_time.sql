alter table public.household_tasks
 add column due_time time without time zone,
 add constraint task_time_requires_date check(due_time is null or due_on is not null);
grant insert(due_time) on public.household_tasks to authenticated;

create function public.change_household_task_with_time(tid uuid, expected integer, task_title text, task_due date, task_time time without time zone, task_assignee text, completed boolean, remove_task boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 update public.household_tasks t
 set title=trim(task_title),due_on=task_due,due_time=task_time,assignee=task_assignee,done=completed,
 archived_at=case when remove_task then now() else null end,revision=t.revision+1
 where t.id=tid and t.revision=expected and t.archived_at is null
 and exists(select 1 from public.households h where h.id=t.household_id and auth.uid() in(h.member_a,h.member_b));
 if not found then raise exception 'task changed or unavailable'; end if;
end $$;
revoke all on function public.change_household_task_with_time(uuid,integer,text,date,time,text,boolean,boolean) from public,anon;
grant execute on function public.change_household_task_with_time(uuid,integer,text,date,time,text,boolean,boolean) to authenticated;