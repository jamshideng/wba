-- ============================================================
--  0152 — Xodimlar davomati: kunning hamma o'tishlari va tanaffussiz vaqt
--  (Jamshid, 14.12)
--
--  Terminal kirish/chiqishni ajratmaydi — faqat "o'tdi". Shuning uchun:
--    * 60 soniya ichidagi takroriy o'tish bitta deb olinadi (terminal oldida
--      turib qolsa ikki marta yozilmasin);
--    * o'tishlar navbat bilan: 1-kirish, 2-chiqish, 3-kirish, 4-chiqish …
--      ichkarida = Σ (2k − (2k−1)) juftlar;
--    * o'tishlar soni toq bo'lsa — oxirgi kirishning chiqishi yo'q (ketishda
--      o'tilmagan yoki bitta o'tish tushib qolgan) → toq = true, UI belgilaydi.
--  Umumiy vaqt (birinchi → oxirgi) v_xodim_davomat_kun dagidek qoladi.
-- ============================================================

create or replace view v_xodim_otishlar
with (security_invoker = on) as
with h as (
  select kod, vaqt,
         (vaqt at time zone 'Asia/Tashkent')::date as sana,
         lag(vaqt) over (partition by kod, (vaqt at time zone 'Asia/Tashkent')::date order by vaqt) as oldingi
  from faceid_hodisa
), t as (
  select kod, sana, vaqt from h
  where oldingi is null or vaqt - oldingi > interval '60 seconds'
), n as (
  select kod, sana, vaqt,
         row_number() over (partition by kod, sana order by vaqt) as tartib,
         lead(vaqt)   over (partition by kod, sana order by vaqt) as keyingi
  from t
)
select
  n.kod,
  coalesce(s.ism, n.kod)                     as ism,
  s.teacher_id,
  s.profile_id,
  s.boshqa_xodim_id,
  n.sana,
  array_agg(n.vaqt order by n.vaqt)          as otishlar,
  count(*)::int                              as soni,
  min(n.vaqt)                                as keldi,
  max(n.vaqt)                                as ketdi,
  case when count(*) >= 2
       then (extract(epoch from max(n.vaqt) - min(n.vaqt)) / 60)::int end   as umumiy_daqiqa,
  case when count(*) >= 2
       then (sum(extract(epoch from n.keyingi - n.vaqt)) filter (where n.tartib % 2 = 1 and n.keyingi is not null) / 60)::int
  end                                        as ichkarida_daqiqa,
  (count(*) % 2 = 1)                         as toq
from n
left join faceid_shaxs s on s.kod = n.kod
group by n.kod, s.ism, s.teacher_id, s.profile_id, s.boshqa_xodim_id, n.sana;

comment on view v_xodim_otishlar is
  'Xodim kunlik o''tishlari (60 s takror tashlanadi). ichkarida_daqiqa — 1-2, 3-4 … juftlar yig''indisi; toq = oxirgi kirishning chiqishi yo''q.';

grant select on v_xodim_otishlar to authenticated;
