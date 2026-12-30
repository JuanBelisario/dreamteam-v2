begin;
do $$
declare a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); c uuid:=gen_random_uuid(); h uuid:=gen_random_uuid(); i uuid:=gen_random_uuid();
begin
insert into auth.users(id,email,email_confirmed_at) select x,x::text||'@example.invalid',now() from unnest(array[a,b,c]) x;
insert into private.household_setup(id,email_a,email_b) values(h,a::text||'@example.invalid',b::text||'@example.invalid');
perform set_config('request.jwt.claim.sub',a::text,true);
if public.join_my_household()<>'ready' then raise exception 'first';end if;
if not exists(select from public.households where id=h and member_a=a and member_b is null) then raise exception 'owner alone';end if;
perform set_config('request.jwt.claim.sub',b::text,true);
if public.join_my_household()<>'ready' then raise exception 'second';end if;
perform public.record_movement(h,i,current_date,'a','ARS',10000,'Casa',6000,1500,null,false);
perform public.record_movement(h,i,current_date,'a','ARS',10000,'Casa',6000,1500,null,false);
perform public.record_movement(h,gen_random_uuid(),current_date,'b','ARS',4000,null,null,null,null,true);
set local role authenticated;
if (select sum(net_a_minor) from public.ledger_effects where household_id=h)<>0 or (select count(*) from public.ledger)<>2 then raise exception 'balance';end if;
perform set_config('request.jwt.claim.sub',c::text,true);
if exists(select from public.ledger) or public.join_my_household()<>'unlisted' then raise exception 'isolation';end if;
end $$;
rollback;