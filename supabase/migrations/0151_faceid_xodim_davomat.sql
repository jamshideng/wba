-- ============================================================
--  0151 — Xodimlar davomati: Hikvision Face ID terminali (Jamshid, 14.12)
--
--  Terminal (DS-K1T343MWX, markaz Wi-Fi'da) ENWIN'ga ISUP orqali ulangan —
--  o'quvchilar (2+6) ularniki. Xodimlar ham shu terminalda, lekin alohida
--  raqam bilan: WBAX001, WBAX002 … Terminal sozlamalariga tegilmaydi.
--
--  Oqim: admin kompyuteridagi ko'prik dasturi (scripts/faceid) terminal
--  jurnalini ISAPI orqali O'QIYDI va faceid_yoz() ga yuboradi.
--
--  Xavfsizlik (dastur kirish huquqi cheklangan kompyuterda turadi):
--    * service_role ishlatilmaydi. Dasturda faqat anon kalit + 'faceid_sir'
--      (Vault). Bu sir bilan FAQAT WBAX hodisa qo'shish va aloqa belgisi
--      yozish mumkin — o'qish, o'zgartirish, o'chirish yo'q.
--    * Sir Vault'ga qo'lda qo'yiladi (migratsiyada yo'q):
--        select vault.create_secret('<kamida 32 belgili tasodifiy>', 'faceid_sir');
--    * Sir yo'q bo'lsa — hech narsa yozilmaydi.
-- ============================================================

-- ------------------------------------------------------------
--  1. Terminaldagi xodim raqami → saytdagi xodim
-- ------------------------------------------------------------
create table if not exists faceid_shaxs (
  kod              text primary key check (kod ~ '^WBAX[0-9]{3}$'),
  ism              text not null check (length(trim(ism)) > 0),
  teacher_id       text   references teachers (id) on delete set null,
  profile_id       uuid   references profiles (id) on delete set null,
  boshqa_xodim_id  bigint references boshqa_xodimlar (id) on delete set null,
  faol             boolean not null default true,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint faceid_shaxs_bitta_bog check (num_nonnulls(teacher_id, profile_id, boshqa_xodim_id) <= 1)
);

comment on table faceid_shaxs is
  'Face ID terminalidagi xodim raqami (WBAX001) va saytdagi xodim. O''chirilmaydi — faol = false.';

-- ------------------------------------------------------------
--  2. Hodisalar — terminal jurnalidan ko'chgan har bir o'tish
-- ------------------------------------------------------------
create table if not exists faceid_hodisa (
  id         bigint generated always as identity primary key,
  qurilma    text        not null,  -- terminal seriya raqami
  serial_no  bigint      not null,  -- terminal jurnalidagi raqam
  kod        text        not null check (kod ~ '^WBAX[0-9]{3}$'),
  vaqt       timestamptz not null,
  qabul      timestamptz not null default now(),
  -- terminal qayta o'rnatilsa serial_no boshidan boshlanadi — vaqt ham kalitda
  unique (qurilma, serial_no, vaqt)
);

comment on table faceid_hodisa is 'Face ID terminalidan kelgan xodim o''tishlari. Faqat faceid_yoz() yozadi.';

create index if not exists faceid_hodisa_vaqt_idx on faceid_hodisa (vaqt desc);
create index if not exists faceid_hodisa_kod_idx  on faceid_hodisa (kod, vaqt desc);

-- ------------------------------------------------------------
--  3. Ko'prik dasturi bilan aloqa (kompyuter o'chiq qolsa ko'rinadi)
-- ------------------------------------------------------------
create table if not exists faceid_qurilma (
  qurilma        text primary key,
  oxirgi_aloqa   timestamptz not null default now(),
  oxirgi_serial  bigint,
  holat          jsonb not null default '{}'::jsonb  -- terminal javob beryaptimi, yo'qolgan xodimlar
);

comment on table faceid_qurilma is 'Ko''prik dasturining oxirgi aloqasi. 10 daqiqadan eski — kompyuter yoki terminal o''chiq.';

drop trigger if exists faceid_shaxs_set_updated_at on faceid_shaxs;
create trigger faceid_shaxs_set_updated_at before update on faceid_shaxs
  for each row execute function set_updated_at();

drop trigger if exists faceid_shaxs_audit on faceid_shaxs;
create trigger faceid_shaxs_audit after insert or update or delete on faceid_shaxs
  for each row execute function audit_trigger();

-- ------------------------------------------------------------
--  4. RLS
-- ------------------------------------------------------------
alter table faceid_shaxs   enable row level security;
alter table faceid_shaxs   force row level security;
alter table faceid_hodisa  enable row level security;
alter table faceid_hodisa  force row level security;
alter table faceid_qurilma enable row level security;
alter table faceid_qurilma force row level security;

drop policy if exists faceid_shaxs_xodim on faceid_shaxs;
create policy faceid_shaxs_xodim on faceid_shaxs for select to authenticated
  using (app_is_staff() or teacher_id = app_teacher_id());

drop policy if exists faceid_shaxs_admin on faceid_shaxs;
create policy faceid_shaxs_admin on faceid_shaxs for all to authenticated
  using (app_is_admin()) with check (app_is_admin());

drop policy if exists faceid_hodisa_xodim on faceid_hodisa;
create policy faceid_hodisa_xodim on faceid_hodisa for select to authenticated
  using (
    app_is_staff()
    or exists (select 1 from faceid_shaxs s where s.kod = faceid_hodisa.kod and s.teacher_id = app_teacher_id())
  );

drop policy if exists faceid_qurilma_xodim on faceid_qurilma;
create policy faceid_qurilma_xodim on faceid_qurilma for select to authenticated
  using (app_is_staff());

grant select, insert, update on faceid_shaxs to authenticated;
grant select on faceid_hodisa, faceid_qurilma to authenticated;
grant all on faceid_shaxs, faceid_hodisa, faceid_qurilma to service_role;

-- ------------------------------------------------------------
--  5. Ko'prik dasturi uchun yagona kirish: faceid_yoz()
-- ------------------------------------------------------------
create or replace function faceid_yoz(p_sir text, p_qurilma text, p_hodisalar jsonb, p_holat jsonb default '{}'::jsonb)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_sir   text;
  v_jami  int;
  v_yangi int := 0;
begin
  select decrypted_secret into v_sir from vault.decrypted_secrets where name = 'faceid_sir';
  if v_sir is null or length(v_sir) < 32 or p_sir is null or p_sir <> v_sir then
    raise exception 'Ruxsat yo''q' using errcode = '42501';
  end if;
  if p_qurilma is null or p_qurilma !~ '^[A-Za-z0-9_-]{4,64}$' then
    raise exception 'Qurilma raqami noto''g''ri' using errcode = '22023';
  end if;
  if p_hodisalar is null or jsonb_typeof(p_hodisalar) <> 'array' then
    raise exception 'Hodisalar ro''yxat bo''lishi kerak' using errcode = '22023';
  end if;
  v_jami := jsonb_array_length(p_hodisalar);
  if v_jami > 500 then
    raise exception 'Bir yuborishda 500 tadan ko''p hodisa' using errcode = '22023';
  end if;
  if p_holat is null or jsonb_typeof(p_holat) <> 'object' or length(p_holat::text) > 4000 then
    p_holat := '{}'::jsonb;
  end if;

  with kir as (
    select (h->>'serial_no')::bigint as serial_no, h->>'kod' as kod, (h->>'vaqt')::timestamptz as vaqt
    from jsonb_array_elements(p_hodisalar) h
  ), yoz as (
    insert into faceid_hodisa (qurilma, serial_no, kod, vaqt)
    select p_qurilma, serial_no, kod, vaqt from kir
    where serial_no > 0
      and kod ~ '^WBAX[0-9]{3}$'
      and vaqt between now() - interval '60 days' and now() + interval '10 minutes'
    on conflict (qurilma, serial_no, vaqt) do nothing
    returning 1
  )
  select count(*) into v_yangi from yoz;

  insert into faceid_qurilma (qurilma, oxirgi_aloqa, oxirgi_serial, holat)
  values (p_qurilma, now(),
          (select max(serial_no) from faceid_hodisa where qurilma = p_qurilma),
          p_holat)
  on conflict (qurilma) do update
    set oxirgi_aloqa = excluded.oxirgi_aloqa,
        oxirgi_serial = excluded.oxirgi_serial,
        holat = excluded.holat;

  return jsonb_build_object('qabul', v_jami, 'yangi', v_yangi);
end $$;

revoke all on function faceid_yoz(text, text, jsonb, jsonb) from public;
grant execute on function faceid_yoz(text, text, jsonb, jsonb) to anon, authenticated;

-- Ko'prik dasturi terminalda kimlar bo'lishi kerakligini bilishi uchun:
-- faqat faol raqamlar (ism ham, bog'lanish ham berilmaydi).
create or replace function faceid_kodlar(p_sir text)
returns text[]
language plpgsql stable security definer set search_path = public as $$
declare v_sir text;
begin
  select decrypted_secret into v_sir from vault.decrypted_secrets where name = 'faceid_sir';
  if v_sir is null or length(v_sir) < 32 or p_sir is null or p_sir <> v_sir then
    raise exception 'Ruxsat yo''q' using errcode = '42501';
  end if;
  return coalesce((select array_agg(kod order by kod) from faceid_shaxs where faol), '{}');
end $$;

revoke all on function faceid_kodlar(text) from public;
grant execute on function faceid_kodlar(text) to anon, authenticated;

-- ------------------------------------------------------------
--  6. Kunlik ko'rinish: birinchi kelish, oxirgi ketish (Toshkent vaqti)
-- ------------------------------------------------------------
create or replace view v_xodim_davomat_kun
with (security_invoker = on) as
select
  h.kod,
  coalesce(s.ism, h.kod)                              as ism,
  s.teacher_id,
  s.profile_id,
  s.boshqa_xodim_id,
  (h.vaqt at time zone 'Asia/Tashkent')::date         as sana,
  min(h.vaqt)                                         as keldi,
  max(h.vaqt)                                         as ketdi,
  count(*)::int                                       as soni
from faceid_hodisa h
left join faceid_shaxs s on s.kod = h.kod
group by h.kod, s.ism, s.teacher_id, s.profile_id, s.boshqa_xodim_id, (h.vaqt at time zone 'Asia/Tashkent')::date;

grant select on v_xodim_davomat_kun to authenticated;
