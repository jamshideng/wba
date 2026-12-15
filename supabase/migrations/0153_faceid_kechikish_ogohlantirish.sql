-- ============================================================
--  0153 — Face ID: avtomatik kechikish TAKLIFI va Telegram ogohlantirish
--  (Jamshid, 15.12)
--
--  Kechikish:
--    * Ustoz: kundagi BIRINCHI o'tishi ↔ shu kundagi BIRINCHI darsining
--      boshlanishi (dars kuni, dam kuni, ko'chirilgan dars, zamena —
--      dars_ustozi). Xodim (ustoz emas): faceid_shaxs.ish_boshlanish.
--    * Bag'rikenglik yo'q: 1 daqiqa ham kechikish.
--    * Dars boshlanganidan 15 daqiqa keyin hisoblanadi. O'tish yo'q bo'lsa —
--      'otmagan' (kelmagan yoki o'tishni unutgan); keyin o'tsa — kechikishga
--      aylanadi.
--    * Faqat TAKLIF: admin/direktor/manager/qabulxona tasdiqlasa ustoz
--      kechikishi (ustoz_kechikish → jarima 0100) yoziladi. Shu kunga qo'lda
--      kechikish yozilgan bo'lsa — 'qolda_bor', ikki marta yozilmaydi.
--  Ogohlantirish (Telegram: manager, admin, direktor):
--    * ko'prik aloqasi 15 daqiqadan ko'p yo'q (08:00–21:00) / tiklandi;
--    * kompyuter terminalni ko'rmayapti / tiklandi;
--    * terminalda yo'q xodimlar;
--    * yangi kechikish takliflari va terminaldan o'tmaganlar.
--  Chaqiruvchi: pg_cron har 5 daqiqa → POST /api/cron/faceid (cron_sir).
-- ============================================================

-- ------------------------------------------------------------
-- 1. Ustoz bo'lmagan xodimlarning ish vaqti
-- ------------------------------------------------------------
alter table faceid_shaxs add column if not exists ish_boshlanish time;
alter table faceid_shaxs add column if not exists ish_tugash time;
alter table faceid_shaxs add column if not exists ish_kunlari smallint[] not null default '{1,2,3,4,5,6}'
  check (cardinality(ish_kunlari) > 0 and ish_kunlari <@ array[1,2,3,4,5,6,7]::smallint[]);

comment on column faceid_shaxs.ish_boshlanish is 'Ustoz bo''lmagan xodim ish boshlanishi (kechikish shundan). Ustozga — dars jadvali.';
comment on column faceid_shaxs.ish_kunlari is 'ISO hafta kunlari: 1 = dushanba … 7 = yakshanba.';

-- Muhammadamin (admin): 08:30–20:00 (Jamshid, 15.12)
update faceid_shaxs set ish_boshlanish = '08:30', ish_tugash = '20:00'
where kod = 'WBAX010' and teacher_id is null and ish_boshlanish is null;

-- ------------------------------------------------------------
-- 2. Kechikish takliflari
-- ------------------------------------------------------------
create table if not exists faceid_kechikish (
  id               bigint generated always as identity primary key,
  sana             date not null,
  kod              text not null references faceid_shaxs (kod) on delete cascade,
  teacher_id       text references teachers (id) on delete cascade,
  profile_id       uuid references profiles (id) on delete set null,
  group_id         text references groups (id) on delete set null,
  reja             time not null,          -- dars yoki ish boshlanishi
  keldi            timestamptz,            -- birinchi o'tish; null = terminaldan o'tmagan
  daqiqa           int,
  holat            text not null default 'kutilmoqda'
                   check (holat in ('kutilmoqda', 'tasdiqlandi', 'rad', 'qolda_bor', 'otmagan')),
  kechikish_id     uuid references ustoz_kechikish (id) on delete set null,
  korib_chiqdi     uuid references profiles (id) on delete set null,
  korib_chiqilgan  timestamptz,
  xabar_yuborildi  boolean not null default false,
  created_at       timestamptz not null default now(),
  unique (sana, kod)
);

comment on table faceid_kechikish is
  'Face ID kechikish takliflari. Tasdiqlansa ustoz_kechikish ga yoziladi (jarima 0100). Faqat funksiyalar yozadi.';

create index if not exists faceid_kechikish_holat_idx on faceid_kechikish (holat, sana desc);

alter table faceid_kechikish enable row level security;
alter table faceid_kechikish force row level security;

drop policy if exists faceid_kechikish_xodim on faceid_kechikish;
create policy faceid_kechikish_xodim on faceid_kechikish for select to authenticated
  using (app_is_staff() or teacher_id = app_teacher_id());

revoke all on faceid_kechikish from anon, authenticated;
grant select on faceid_kechikish to authenticated;
grant all on faceid_kechikish to service_role;

-- ------------------------------------------------------------
-- 3. Takliflarni yig'ish (cron)
-- ------------------------------------------------------------
create or replace function faceid_kechikish_yig()
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_bugun date := bugun_toshkent();
  v_soat  time := (now() at time zone 'Asia/Tashkent')::time;
  v_n     int;
begin
  if auth.uid() is not null and not app_is_staff() then
    raise exception 'Ruxsat yo''q' using errcode = '42501';
  end if;

  with reja as (
    -- ustoz: bugungi birinchi darsi
    select s.kod, s.teacher_id, null::uuid as profile_id, d.group_id, d.boshlanish as reja
    from faceid_shaxs s
    cross join lateral (
      select g.id as group_id, g.boshlanish
      from groups g
      where g.holat = 'faol'
        and g.boshlanish is not null
        and dars_ustozi(g.id, v_bugun) = s.teacher_id
        and guruh_dars_kuni(g.id, v_bugun)
        and (not dam_kunimi(v_bugun)
             or exists (select 1 from lessons l
                        where l.group_id = g.id and l.sana = v_bugun and l.kochirilgan_dan is not null))
      order by g.boshlanish
      limit 1
    ) d
    where s.faol and s.teacher_id is not null
    union all
    -- ustoz bo'lmagan xodim: ish vaqti
    select s.kod, null, s.profile_id, null, s.ish_boshlanish
    from faceid_shaxs s
    where s.faol and s.teacher_id is null and s.ish_boshlanish is not null
      and extract(isodow from v_bugun)::smallint = any (s.ish_kunlari)
      and not dam_kunimi(v_bugun)
  ), t as (
    select r.*,
           (select min(h.vaqt) from faceid_hodisa h
            where h.kod = r.kod and (h.vaqt at time zone 'Asia/Tashkent')::date = v_bugun) as keldi
    from reja r
    -- time + interval yarim tundan o'tib aylanadi (23:50 + 15 = 00:05) — shuning uchun ayirma
    where v_soat - r.reja >= interval '15 minutes'
  ), yangi as (
    select t.*,
           case when t.keldi is null then null
                else floor(extract(epoch from ((t.keldi at time zone 'Asia/Tashkent')::time - t.reja)) / 60)::int
           end as daq
    from t
  )
  insert into faceid_kechikish (sana, kod, teacher_id, profile_id, group_id, reja, keldi, daqiqa, holat)
  select v_bugun, y.kod, y.teacher_id, y.profile_id, y.group_id, y.reja, y.keldi, y.daq,
         case when y.keldi is null then 'otmagan'
              when y.teacher_id is not null and exists (
                     select 1 from ustoz_kechikish k where k.teacher_id = y.teacher_id and k.sana = v_bugun)
                then 'qolda_bor'
              else 'kutilmoqda' end
  from yangi y
  where y.keldi is null or y.daq >= 1
  on conflict (sana, kod) do update
    -- "o'tmagan" edi, keyin kechikib o'tdi → kechikish taklifi
    set keldi = excluded.keldi, daqiqa = excluded.daqiqa, holat = excluded.holat, xabar_yuborildi = false
    where faceid_kechikish.holat = 'otmagan' and excluded.keldi is not null;

  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

revoke execute on function faceid_kechikish_yig() from public, anon;
grant execute on function faceid_kechikish_yig() to authenticated, service_role;

-- ------------------------------------------------------------
-- 4. Taklifni ko'rib chiqish: tasdiqlash yoki rad etish
-- ------------------------------------------------------------
create or replace function faceid_kechikish_hal(p_id bigint, p_tasdiq boolean)
returns text
language plpgsql security definer set search_path = public as $$
declare
  t   faceid_kechikish;
  v_k uuid;
begin
  if not app_is_staff() then
    raise exception 'Ruxsat yo''q' using errcode = '42501';
  end if;
  select * into t from faceid_kechikish where id = p_id for update;
  if not found then
    raise exception 'Taklif topilmadi' using errcode = 'P0002';
  end if;
  if t.holat not in ('kutilmoqda', 'otmagan') then
    return t.holat;  -- allaqachon ko'rib chiqilgan
  end if;

  if not p_tasdiq or t.holat = 'otmagan' then
    update faceid_kechikish set holat = 'rad', korib_chiqdi = auth.uid(), korib_chiqilgan = now() where id = p_id;
    return 'rad';
  end if;

  if t.teacher_id is not null then
    -- qo'lda yozilgan bo'lsa — ikki marta yozilmaydi
    if exists (select 1 from ustoz_kechikish k where k.teacher_id = t.teacher_id and k.sana = t.sana) then
      update faceid_kechikish set holat = 'qolda_bor', korib_chiqdi = auth.uid(), korib_chiqilgan = now() where id = p_id;
      return 'qolda_bor';
    end if;
    insert into ustoz_kechikish (sana, group_id, teacher_id, daqiqa, sabab, kiritilgan, kiritdi)
    values (t.sana, t.group_id, t.teacher_id, least(greatest(t.daqiqa, 1), 300),
            format('Face ID: %s da o''tdi, dars %s da',
                   to_char(t.keldi at time zone 'Asia/Tashkent', 'HH24:MI'), to_char(t.reja, 'HH24:MI')),
            t.keldi, auth.uid())
    returning id into v_k;
  end if;

  update faceid_kechikish
  set holat = 'tasdiqlandi', kechikish_id = v_k, korib_chiqdi = auth.uid(), korib_chiqilgan = now()
  where id = p_id;
  return 'tasdiqlandi';
end;
$$;

revoke execute on function faceid_kechikish_hal(bigint, boolean) from public, anon;
grant execute on function faceid_kechikish_hal(bigint, boolean) to authenticated;

-- ------------------------------------------------------------
-- 5. Telegram ogohlantirish holati (uzildi → tiklandi bir marta)
-- ------------------------------------------------------------
create table if not exists faceid_bayroq (
  nom       text primary key,          -- 'aloqa', 'terminal', 'yoq_xodimlar'
  faol      boolean not null default false,
  qiymat    text,
  updated_at timestamptz not null default now()
);

alter table faceid_bayroq enable row level security;
alter table faceid_bayroq force row level security;
revoke all on faceid_bayroq from anon, authenticated;
grant all on faceid_bayroq to service_role;

/* Yuboriladigan xabarlar (HTML). Holatni shu yerning o'zi belgilaydi — faqat cron. */
create or replace function faceid_xabarlar()
returns text[]
language plpgsql security definer set search_path = public as $$
declare
  v_x      text[] := '{}';
  v_soat   time := (now() at time zone 'Asia/Tashkent')::time;
  q        faceid_qurilma;
  v_b      faceid_bayroq;
  v_uzil   boolean;
  v_term   boolean;
  v_yoq    text;
  v_qator  text;
begin
  if auth.uid() is not null then
    raise exception 'Faqat cron' using errcode = '42501';
  end if;
  select * into q from faceid_qurilma order by oxirgi_aloqa desc limit 1;
  if q.qurilma is null then
    return v_x;  -- ko'prik hali ulanmagan
  end if;

  -- (a) ko'prik aloqasi — faqat ish vaqtida tekshiriladi, tiklanishi har doim
  v_uzil := q.oxirgi_aloqa < now() - interval '15 minutes';
  select * into v_b from faceid_bayroq where nom = 'aloqa';
  if v_uzil and coalesce(v_b.faol, false) = false and v_soat between '08:00' and '21:00' then
    insert into faceid_bayroq (nom, faol, updated_at) values ('aloqa', true, now())
    on conflict (nom) do update set faol = true, updated_at = now();
    v_x := v_x || format('<b>Face ID: aloqa uzildi</b>%sAdmin kompyuteridagi dastur %s dan beri signal bermayapti. Kompyuter yoqiqmi, internet bormi — tekshiring. Yozuvlar terminalda saqlanadi.',
                         chr(10), to_char(q.oxirgi_aloqa at time zone 'Asia/Tashkent', 'HH24:MI'));
  elsif not v_uzil and coalesce(v_b.faol, false) then
    update faceid_bayroq set faol = false, updated_at = now() where nom = 'aloqa';
    v_x := v_x || '<b>Face ID: aloqa tiklandi</b>'::text;
  end if;

  -- (b) kompyuter ishlayapti, lekin terminalni ko'rmayapti
  if not v_uzil then
    v_term := coalesce(q.holat->>'terminal', 'ok') <> 'ok';
    select * into v_b from faceid_bayroq where nom = 'terminal';
    if v_term and coalesce(v_b.faol, false) = false then
      insert into faceid_bayroq (nom, faol, updated_at) values ('terminal', true, now())
      on conflict (nom) do update set faol = true, updated_at = now();
      v_x := v_x || format('<b>Face ID: kompyuter terminalni ko''rmayapti</b>%sTerminal yoqiqmi, kabel ulanganmi, IP o''zgarmaganmi — tekshiring. (%s)',
                           chr(10), coalesce(q.holat->>'xato', q.holat->>'terminal'));
    elsif not v_term and coalesce(v_b.faol, false) then
      update faceid_bayroq set faol = false, updated_at = now() where nom = 'terminal';
      v_x := v_x || '<b>Face ID: terminal yana ko''rinyapti</b>'::text;
    end if;

    -- (c) terminaldan o'chib ketgan xodimlar (ro'yxat o'zgarsa yana xabar)
    select string_agg(e, ', ' order by e) into v_yoq
    from jsonb_array_elements_text(coalesce(q.holat->'yoq_xodimlar', '[]'::jsonb)) e;
    select * into v_b from faceid_bayroq where nom = 'yoq_xodimlar';
    if v_yoq is not null and v_yoq is distinct from v_b.qiymat then
      insert into faceid_bayroq (nom, faol, qiymat, updated_at) values ('yoq_xodimlar', true, v_yoq, now())
      on conflict (nom) do update set faol = true, qiymat = v_yoq, updated_at = now();
      v_x := v_x || format('<b>Face ID: terminalda yo''q xodimlar</b>%s%s%sTerminalga qayta kiriting.', chr(10), v_yoq, chr(10));
    elsif v_yoq is null and coalesce(v_b.faol, false) then
      update faceid_bayroq set faol = false, qiymat = null, updated_at = now() where nom = 'yoq_xodimlar';
    end if;
  end if;

  -- (d) yangi kechikish takliflari va terminaldan o'tmaganlar
  select string_agg(
           format('• %s — %s', s.ism,
                  case when k.holat = 'otmagan'
                       then format('%s da %s, terminaldan o''tmagan',
                                   to_char(k.reja, 'HH24:MI'), case when k.teacher_id is null then 'ish' else 'dars' end)
                       else format('<b>%s daq</b> kechikdi (%s %s, o''tdi %s)%s',
                                   k.daqiqa, case when k.teacher_id is null then 'ish' else 'dars' end,
                                   to_char(k.reja, 'HH24:MI'), to_char(k.keldi at time zone 'Asia/Tashkent', 'HH24:MI'),
                                   case when k.holat = 'qolda_bor' then ' — qo''lda yozilgan' else '' end)
                  end),
           chr(10) order by k.reja, s.ism)
    into v_qator
  from faceid_kechikish k join faceid_shaxs s on s.kod = k.kod
  where not k.xabar_yuborildi and k.sana = bugun_toshkent();
  if v_qator is not null then
    update faceid_kechikish set xabar_yuborildi = true where not xabar_yuborildi and sana = bugun_toshkent();
    v_x := v_x || format('<b>Face ID: kechikishlar</b>%s%s%sSaytda tasdiqlang: Xodimlar davomati → Kechikish takliflari.',
                         chr(10), v_qator, chr(10));
  end if;

  return v_x;
end;
$$;

revoke execute on function faceid_xabarlar() from public, anon, authenticated;
grant execute on function faceid_xabarlar() to service_role;

/* Kimga: manager, admin, direktor (Telegram'ga ulangan, faol) */
create or replace function faceid_chatlar()
returns bigint[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct u.chat_id), '{}')
  from telegram_ulanish u
  join profiles p on p.id = u.profile_id
  where u.holat = 'faol' and p.holat = 'faol' and p.rol in ('manager', 'admin', 'direktor')
$$;

revoke execute on function faceid_chatlar() from public, anon, authenticated;
grant execute on function faceid_chatlar() to service_role;

-- ------------------------------------------------------------
-- 6. Jadval: har 5 daqiqa → /api/cron/faceid
-- ------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_available_extensions where name = 'pg_cron')
     or not exists (select 1 from pg_available_extensions where name = 'pg_net') then
    raise notice 'pg_cron/pg_net yo''q — Face ID jadvali qo''yilmadi (lokal test).';
    return;
  end if;
  create extension if not exists pg_cron;
  create extension if not exists pg_net;
  perform cron.unschedule(jobid) from cron.job where jobname = 'faceid';
  perform cron.schedule('faceid', '*/5 * * * *', $c$
    select net.http_post(
      url := 'https://wbalc.uz/api/cron/faceid',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || coalesce((select decrypted_secret from vault.decrypted_secrets where name = 'cron_sir'), '')),
      body := '{}'::jsonb,
      timeout_milliseconds := 30000)
  $c$);
end $$;
