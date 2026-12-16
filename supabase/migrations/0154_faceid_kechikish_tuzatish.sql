-- ============================================================
--  0154 — Face ID kechikish: o'quvchisiz guruh va kechroq yopilgan guruh
--  (Jamshid, 16.12)
--
--  Xato (16.12): Diana — G02 (08:30, Toq) da faol o'quvchi 0 ta edi, guruh
--  09:10 da yopildi, lekin 08:45 da "terminaldan o'tmagan" taklifi yozilgan
--  va keyin qayta ko'rilmagan.
--
--  Tuzatish:
--    1) Dars faqat FAOL o'quvchisi bor guruhda hisoblanadi (davomat
--       eslatmasi bilan bir xil).
--    2) Bugungi hali ko'rib chiqilmagan takliflar ('kutilmoqda', 'otmagan')
--       har yig'ishda qayta hisoblanadi: endi kerak bo'lmasa — o'chadi;
--       darsi/vaqti/holati o'zgargan bo'lsa — yangilanadi va xabar qayta
--       ketadi. Ko'rib chiqilganlarga (tasdiqlandi/rad/qolda_bor) tegilmaydi.
-- ============================================================

/* Bugun kim, qaysi dars/ish vaqtiga nisbatan, qachon keldi (15 daqiqa o'tganlar) */
create or replace function faceid_kechikish_kerak(p_sana date, p_soat time)
returns table (kod text, teacher_id text, profile_id uuid, group_id text, reja time, keldi timestamptz, daqiqa int, holat text)
language sql stable security definer set search_path = public as $$
  with reja as (
    select s.kod, s.teacher_id, null::uuid as profile_id, d.group_id, d.boshlanish as reja
    from faceid_shaxs s
    cross join lateral (
      select g.id as group_id, g.boshlanish
      from groups g
      where g.holat = 'faol'
        and g.boshlanish is not null
        and dars_ustozi(g.id, p_sana) = s.teacher_id
        and guruh_dars_kuni(g.id, p_sana)
        and (not dam_kunimi(p_sana)
             or exists (select 1 from lessons l
                        where l.group_id = g.id and l.sana = p_sana and l.kochirilgan_dan is not null))
        -- 0154: o'quvchisiz guruh — dars yo'q
        and exists (select 1 from enrollments e where e.group_id = g.id and e.holat = 'faol')
      order by g.boshlanish
      limit 1
    ) d
    where s.faol and s.teacher_id is not null
    union all
    select s.kod, null, s.profile_id, null, s.ish_boshlanish
    from faceid_shaxs s
    where s.faol and s.teacher_id is null and s.ish_boshlanish is not null
      and extract(isodow from p_sana)::smallint = any (s.ish_kunlari)
      and not dam_kunimi(p_sana)
  ), t as (
    select r.*,
           (select min(h.vaqt) from faceid_hodisa h
            where h.kod = r.kod and (h.vaqt at time zone 'Asia/Tashkent')::date = p_sana) as keldi
    from reja r
    -- time + interval yarim tundan o'tib aylanadi — shuning uchun ayirma
    where p_soat - r.reja >= interval '15 minutes'
  ), y as (
    select t.*,
           case when t.keldi is null then null
                else floor(extract(epoch from ((t.keldi at time zone 'Asia/Tashkent')::time - t.reja)) / 60)::int
           end as daq
    from t
  )
  select y.kod, y.teacher_id, y.profile_id, y.group_id, y.reja, y.keldi, y.daq,
         case when y.keldi is null then 'otmagan'
              when y.teacher_id is not null and exists (
                     select 1 from ustoz_kechikish k where k.teacher_id = y.teacher_id and k.sana = p_sana)
                then 'qolda_bor'
              else 'kutilmoqda' end
  from y
  where y.keldi is null or y.daq >= 1
$$;

revoke execute on function faceid_kechikish_kerak(date, time) from public, anon, authenticated;
grant execute on function faceid_kechikish_kerak(date, time) to service_role;

create or replace function faceid_kechikish_yig()
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_bugun date := bugun_toshkent();
  v_soat  time := (now() at time zone 'Asia/Tashkent')::time;
  v_ochdi int;
  v_n     int;
begin
  if auth.uid() is not null and not app_is_staff() then
    raise exception 'Ruxsat yo''q' using errcode = '42501';
  end if;

  -- endi kerak bo'lmagan, hali ko'rib chiqilmagan takliflar (guruh yopildi, dars ko'chdi …)
  delete from faceid_kechikish k
  where k.sana = v_bugun
    and k.holat in ('kutilmoqda', 'otmagan')
    and not exists (select 1 from faceid_kechikish_kerak(v_bugun, v_soat) r where r.kod = k.kod);
  get diagnostics v_ochdi = row_count;

  insert into faceid_kechikish (sana, kod, teacher_id, profile_id, group_id, reja, keldi, daqiqa, holat)
  select v_bugun, r.kod, r.teacher_id, r.profile_id, r.group_id, r.reja, r.keldi, r.daqiqa, r.holat
  from faceid_kechikish_kerak(v_bugun, v_soat) r
  on conflict (sana, kod) do update
    set reja = excluded.reja, group_id = excluded.group_id, keldi = excluded.keldi,
        daqiqa = excluded.daqiqa, holat = excluded.holat,
        xabar_yuborildi = case
          when (faceid_kechikish.reja, faceid_kechikish.group_id, faceid_kechikish.holat, faceid_kechikish.daqiqa)
               is distinct from (excluded.reja, excluded.group_id, excluded.holat, excluded.daqiqa)
          then false else faceid_kechikish.xabar_yuborildi end
    -- faqat hali ko'rib chiqilmaganlar qayta hisoblanadi
    where faceid_kechikish.holat in ('kutilmoqda', 'otmagan');

  get diagnostics v_n = row_count;
  return v_n + v_ochdi;
end;
$$;

revoke execute on function faceid_kechikish_yig() from public, anon;
grant execute on function faceid_kechikish_yig() to authenticated, service_role;
