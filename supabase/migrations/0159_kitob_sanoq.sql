-- ============================================================
-- 0159 — kitoblar: qo'lda sanoq (ombordagi haqiqiy son)
--
--  Kitob hisobsiz berib yuborilgan, yo'qolgan yoki ortiqcha chiqqan
--  bo'lishi mumkin. Rahbariyat (direktor, admin, manager) kitob
--  sahifasida "omborda hozir nechta" deb haqiqiy sonni yozadi, sabab
--  majburiy. Farq kitob_tuzatish jadvaliga yoziladi (tarix saqlanadi).
--
--    omborda = kirim (bekor emas) + tuzatish − berilgan
--    bo'sh   = omborda − band
-- ============================================================

create table if not exists kitob_tuzatish (
  id         uuid primary key default gen_random_uuid(),
  kitob_id   uuid not null references kitoblar(id) on delete restrict,
  farq       int  not null check (farq <> 0 and farq between -10000 and 10000),
  oldin      int  not null,
  keyin      int  not null check (keyin between 0 and 10000),
  sabab      text not null check (length(trim(sabab)) between 3 and 300),
  kiritdi    uuid default auth.uid() references profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists kitob_tuzatish_kitob_idx on kitob_tuzatish (kitob_id, created_at desc);

alter table kitob_tuzatish enable row level security;
drop policy if exists kitob_tuzatish_read on kitob_tuzatish;
create policy kitob_tuzatish_read on kitob_tuzatish for select to authenticated
  using (app_is_admin());
-- yozish faqat kitob_sanoq() orqali


-- ------------------------------------------------------------
-- Qoldiq: tuzatish ustuni qo'shildi
-- ------------------------------------------------------------

drop function if exists kitob_qoldiq();
create function kitob_qoldiq()
returns table (
  kitob_id uuid, nom text, subject_id text, holat text, izoh text,
  kelgan int, tuzatish int, berilgan int, qaytarilgan int, band int, omborda int, bosh int
)
language sql stable security definer set search_path = public as $$
  select k.id, k.nom, k.subject_id, k.holat, k.izoh,
         coalesce(ki.n, 0)::int                                                          as kelgan,
         coalesce(tz.n, 0)::int                                                          as tuzatish,
         coalesce(o.berilgan, 0)::int                                                    as berilgan,
         coalesce(o.qaytarilgan, 0)::int                                                 as qaytarilgan,
         coalesce(o.band, 0)::int                                                        as band,
         (coalesce(ki.n, 0) + coalesce(tz.n, 0) - coalesce(o.berilgan, 0))::int          as omborda,
         (coalesce(ki.n, 0) + coalesce(tz.n, 0) - coalesce(o.berilgan, 0) - coalesce(o.band, 0))::int as bosh
  from kitoblar k
  left join lateral (select sum(soni) as n from kitob_kirim where kitob_id = k.id and not bekor) ki on true
  left join lateral (select sum(farq) as n from kitob_tuzatish where kitob_id = k.id) tz on true
  left join lateral (
    select count(*) filter (where b.holat = 'berildi'    and bo.holat = 'faol')       as berilgan,
           count(*) filter (where b.holat = 'kutilmoqda' and bo.holat = 'faol')       as band,
           count(*) filter (where bo.holat = 'qaytarildi')                            as qaytarilgan
    from kitob_buyurtmalar b
    join kitob_buyurtma_oquvchilar bo on bo.buyurtma_id = b.id
    where b.kitob_id = k.id
  ) o on true
  where app_is_admin() or app_teacher_id() is not null
  order by k.holat, k.nom
$$;
revoke execute on function kitob_qoldiq() from public, anon;
grant  execute on function kitob_qoldiq() to authenticated, service_role;

/* Ichki: omborda (huquq tekshiruvisiz) */
create or replace function kitob_omborda_ichki(p_kitob uuid) returns int
language sql stable security definer set search_path = public as $$
  select ((select coalesce(sum(soni), 0) from kitob_kirim where kitob_id = p_kitob and not bekor)
        + (select coalesce(sum(farq), 0) from kitob_tuzatish where kitob_id = p_kitob)
        - (select count(*) from kitob_buyurtmalar b join kitob_buyurtma_oquvchilar bo on bo.buyurtma_id = b.id
            where b.kitob_id = p_kitob and bo.holat = 'faol' and b.holat = 'berildi'))::int
$$;
revoke execute on function kitob_omborda_ichki(uuid) from public, anon, authenticated;

/* Ichki: bo'sh qoldiq — endi tuzatish ham hisobda */
create or replace function kitob_bosh_ichki(p_kitob uuid) returns int
language sql stable security definer set search_path = public as $$
  select ((select coalesce(sum(soni), 0) from kitob_kirim where kitob_id = p_kitob and not bekor)
        + (select coalesce(sum(farq), 0) from kitob_tuzatish where kitob_id = p_kitob)
        - (select count(*) from kitob_buyurtmalar b join kitob_buyurtma_oquvchilar bo on bo.buyurtma_id = b.id
            where b.kitob_id = p_kitob and bo.holat = 'faol' and b.holat in ('berildi', 'kutilmoqda')))::int
$$;
revoke execute on function kitob_bosh_ichki(uuid) from public, anon, authenticated;


-- ------------------------------------------------------------
-- Sanoq: omborda haqiqatda nechta bo'lsa, shuni yozadi
-- ------------------------------------------------------------

create or replace function kitob_sanoq(p_kitob uuid, p_omborda int, p_sabab text) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_oldin int;
  v_farq  int;
begin
  if not app_is_admin() then
    raise exception 'Qoldiqni direktor, admin yoki manager tuzatadi.';
  end if;
  if p_omborda is null or p_omborda < 0 or p_omborda > 10000 then
    raise exception 'Omborda nechta borligini 0 dan 10000 gacha yozing.';
  end if;
  if length(trim(coalesce(p_sabab, ''))) < 3 then
    raise exception 'Sababini yozing (masalan: hisobsiz berilgan, yo''qolgan, sanab chiqildi).';
  end if;
  perform 1 from kitoblar where id = p_kitob for update;
  if not found then
    raise exception 'Kitob topilmadi.';
  end if;

  v_oldin := kitob_omborda_ichki(p_kitob);
  v_farq  := p_omborda - v_oldin;
  if v_farq = 0 then
    raise exception 'Omborda hozir ham % ta — o''zgarish yo''q.', v_oldin;
  end if;

  insert into kitob_tuzatish (kitob_id, farq, oldin, keyin, sabab)
  values (p_kitob, v_farq, v_oldin, p_omborda, trim(p_sabab));
  return v_farq;
end;
$$;
revoke execute on function kitob_sanoq(uuid, int, text) from public, anon;
grant  execute on function kitob_sanoq(uuid, int, text) to authenticated, service_role;


-- ------------------------------------------------------------
-- Hisobot: davrdagi tuzatishlar ham
-- ------------------------------------------------------------

drop function if exists kitob_hisobot(date, date);
create function kitob_hisobot(p_dan date, p_gacha date)
returns table (kitob_id uuid, nom text, holat text, kelgan int, tuzatish int, berilgan int, qaytarilgan int)
language sql stable security definer set search_path = public as $$
  select k.id, k.nom, k.holat,
    (select coalesce(sum(soni), 0) from kitob_kirim ki
      where ki.kitob_id = k.id and not ki.bekor and ki.sana between p_dan and p_gacha)::int,
    (select coalesce(sum(farq), 0) from kitob_tuzatish tz
      where tz.kitob_id = k.id and (tz.created_at at time zone 'Asia/Tashkent')::date between p_dan and p_gacha)::int,
    (select count(*) from kitob_buyurtmalar b join kitob_buyurtma_oquvchilar bo on bo.buyurtma_id = b.id
      where b.kitob_id = k.id and bo.holat in ('faol', 'qaytarildi') and b.berildi_vaqt is not null
        and (b.berildi_vaqt at time zone 'Asia/Tashkent')::date between p_dan and p_gacha)::int,
    (select count(*) from kitob_buyurtmalar b join kitob_buyurtma_oquvchilar bo on bo.buyurtma_id = b.id
      where b.kitob_id = k.id and bo.holat = 'qaytarildi'
        and (bo.ozgartirish_vaqt at time zone 'Asia/Tashkent')::date between p_dan and p_gacha)::int
  from kitoblar k
  where app_is_admin()
  order by k.holat, k.nom
$$;
revoke execute on function kitob_hisobot(date, date) from public, anon;
grant  execute on function kitob_hisobot(date, date) to authenticated, service_role;
