-- ============================================================
--  0157 — Xonalar (Jamshid, 18.12)
--
--  Markazda 4 ta dars xonasi: 1 Moscow (10 o'rin), 2 London (12),
--  3 IT (12), 4 Los Vegas (8). Har faol guruh bitta xonaga biriktiriladi.
--
--  Qoidalar:
--   * Bir xonada bir vaqtda ikkita FAOL guruh bo'lmaydi — baza saqlamaydi
--     (dars kunlari kesishsa va vaqt ustma-ust tushsa).
--   * Sig'imdan oshsa — faqat ogohlantirish (UI'da), saqlanadi.
--   * Xonani faqat rahbariyat (app_is_admin) qo'shadi va o'zgartiradi;
--     ko'rish — hamma kirgan foydalanuvchi (ustoz, o'quvchi jadvalida ham).
--   * Xona o'chirilmaydi — faol = false (guruh tarixi buzilmasin).
-- ============================================================

create table xonalar (
  id         bigint generated always as identity primary key,
  raqam      smallint not null unique check (raqam > 0),
  nom        text not null unique check (length(trim(nom)) > 0),
  sigim      smallint not null check (sigim > 0),
  faol       boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table xonalar is 'Dars xonalari (0157). sigim — nechta o''quvchi sig''adi. O''chirilmaydi, faol=false.';

alter table xonalar enable row level security;

create policy xonalar_oqish on xonalar for select to authenticated using (true);
create policy xonalar_qosh on xonalar for insert to authenticated with check (app_is_admin());
create policy xonalar_tahrir on xonalar for update to authenticated using (app_is_admin()) with check (app_is_admin());

grant select, insert, update on xonalar to authenticated;

insert into xonalar (raqam, nom, sigim) values
  (1, 'Moscow', 10),
  (2, 'London', 12),
  (3, 'IT', 12),
  (4, 'Los Vegas', 8);

-- ------------------------------------------------------------
--  Guruh → xona
-- ------------------------------------------------------------
alter table groups add column xona_id bigint references xonalar (id);
create index groups_xona_idx on groups (xona_id) where xona_id is not null;

comment on column groups.xona_id is 'Dars xonasi (0157). Bir xonada bir vaqtda bitta faol guruh.';

-- ------------------------------------------------------------
--  Xona bandmi? Shu xonada shu kunlar va vaqtga to'g'ri keladigan
--  boshqa faol guruh nomi (bo'lmasa null). Formada saqlashdan oldin
--  ham chaqiriladi — xato aniq va hech narsa yarim saqlanmaydi.
-- ------------------------------------------------------------
create or replace function xona_band_guruh(
  p_xona bigint, p_kunlar smallint[], p_bosh time, p_tugash time, p_group text default null
) returns text
language sql stable security definer set search_path = public as $$
  select g.nom || ' (' || to_char(g.boshlanish, 'HH24:MI') || '–' || to_char(g.tugash, 'HH24:MI') || ')'
    from groups g
   where p_xona is not null
     and g.xona_id = p_xona
     and g.holat = 'faol'
     and g.id is distinct from p_group
     and g.kunlar && p_kunlar
     and g.boshlanish < p_tugash
     and p_bosh < g.tugash
   order by g.boshlanish
   limit 1
$$;

revoke execute on function xona_band_guruh(bigint, smallint[], time, time, text) from public, anon;
grant execute on function xona_band_guruh(bigint, smallint[], time, time, text) to authenticated, service_role;

-- To'siq bazada: forma chetlab o'tilsa ham ikki guruh bitta xonaga tushmaydi
create or replace function groups_xona_tekshir() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_band text;
  v_nom  text;
begin
  if new.xona_id is null or new.holat <> 'faol' or new.kunlar is null then
    return new;
  end if;
  -- Bir vaqtda ikki saqlash o'rtasida poyga bo'lmasin: shu xona qatori navbat bilan
  select nom into v_nom from xonalar where id = new.xona_id for update;
  v_band := xona_band_guruh(new.xona_id, new.kunlar, new.boshlanish, new.tugash, new.id);
  if v_band is not null then
    raise exception '% xonasi shu vaqtda band: %. Boshqa xona yoki vaqt tanlang.', v_nom, v_band;
  end if;
  return new;
end;
$$;

revoke execute on function groups_xona_tekshir() from public, anon, authenticated;

create trigger groups_xona_tekshir
  before insert or update of xona_id, kunlar, boshlanish, tugash, holat on groups
  for each row execute function groups_xona_tekshir();

-- Ustoz o'z guruhini tahrirlaganda (0110, guruh_ustoz_tahrir) xona o'zgarmaydi —
-- u funksiya faqat nom va bosqichni yozadi. Xonani rahbariyat biriktiradi (RLS groups_admin_write).
