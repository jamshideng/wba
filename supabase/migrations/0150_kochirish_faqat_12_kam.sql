-- ============================================================
--  0150 — Ko'chirish taklifi faqat oyda 12 tadan kam bo'lsa (Jamshid, 09.12)
-- ============================================================
--  Oyda 12 ta (yoki ko'p) dars qolsa — dam kuniga tushgan dars uchun
--  "ko'chiring" taklifi chiqmaydi (ko'chirish majburiy emas).
--  12 tadan kam bo'lsa — majburiy, taklif faqat yetmagan soniga
--  (12 − N ta, eng oldingi dam kunlaridan). Bitta ko'chirilsa N oshadi,
--  qolgan takliflar soni o'zi kamayadi.
--  Dam olish guruhlari (shanba–yakshanba, oyda 8–9 dars) — 12 qoidasi
--  ularga qo'llanmaydi (0081), takliflar oldingidek hammasi chiqadi.
--  0098 ("Kerak emas" bilan yopilganlar chiqmaydi) saqlanadi.
--  Taklif sanasi SHU OY ichida (Jamshid, 08.12: har oy o'z ichida):
--  avval dam kunidan keyingi bo'sh kun, bo'lmasa oldingi (bugundan keyin).
--  Oldin 10 kun oldinga qarardi — dekabr darsini yanvarga taklif qilardi.
-- ============================================================

create or replace function kochirish_takliflari(p_group text, p_davr text)
returns table (eski date, taklif date, sabab text)
language sql stable security definer set search_path = public as $$
  with g as (
    select g.*,
           case when g.kun_turi = 'dam_olish' then null
                else greatest(12 - guruh_oy_darslari(g.id, p_davr), 0) end as kerak
    from groups g
    where g.id = p_group
  ),
  barcha as (
    select k::date as eski, coalesce(
             -- avval dam kunidan keyingi eng yaqin bo'sh kun (shu oy ichida)
             (select min(t::date) from generate_series(k + interval '1 day', (date_trunc('month', k) + interval '1 month - 1 day'), interval '1 day') t
               where t::date >= bugun_toshkent()
                 and not guruh_dars_kuni(p_group, t::date)
                 and not exists (select 1 from dam_kunlar d where d.sana = t::date)
                 and not exists (select 1 from lessons l where l.group_id = p_group and l.sana = t::date)),
             -- bo'lmasa — undan oldingi eng yaqin bo'sh kun (shu oy, bugundan keyin)
             (select max(t::date) from generate_series(greatest(date_trunc('month', k), bugun_toshkent()::timestamp), k - interval '1 day', interval '1 day') t
               where not guruh_dars_kuni(p_group, t::date)
                 and not exists (select 1 from dam_kunlar d where d.sana = t::date)
                 and not exists (select 1 from lessons l where l.group_id = p_group and l.sana = t::date))
           ) as taklif,
           dk.sabab,
           g.kerak,
           row_number() over (order by k) as tartib
    from g
    cross join generate_series(to_date(p_davr || '-01', 'YYYY-MM-DD'),
                               (to_date(p_davr || '-01', 'YYYY-MM-DD') + interval '1 month' - interval '1 day'),
                               interval '1 day') k
    join dam_kunlar dk on dk.sana = k::date
    where extract(isodow from k)::smallint = any (g.kunlar)
      and not exists (select 1 from lessons l where l.group_id = p_group and l.sana = k::date and l.kochirildi_ga is not null)
      and not exists (select 1 from kochirish_kerakmas x where x.group_id = p_group and x.sana = k::date)
  )
  select eski, taklif, sabab from barcha
  where kerak is null or tartib <= kerak
  order by eski
$$;
revoke execute on function kochirish_takliflari(text, text) from public, anon;
grant execute on function kochirish_takliflari(text, text) to authenticated, service_role;
