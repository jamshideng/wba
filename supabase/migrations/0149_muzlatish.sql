-- ============================================================
-- 0149 — Muzlatish (Jamshid, 02.12)
--
-- To'lovi bor, lekin sababli (kasallik, safar, ta'til…) kelmayotgan
-- o'quvchining BITTA GURUHDAGI o'qishi dan–gacha muzlatiladi.
-- Qarorlar (02.12):
--   pul      — keyingi oyga o'tadi: o'sha oy hisobi muzlatilgan darslar
--              ulushiga kamayadi (mavjud "Qayta hisob" — tuzatish_darslar_qosh,
--              0147), ortiqcha to'lov keyingi oyga. Qarz formulasi o'zgarmaydi.
--   muddat   — cheklovsiz;
--   tasdiq   — admin (rahbariyat) kiritadi, darhol kuchga kiradi;
--   maosh    — kamaygan hisobdan (0147 maosh_qatorlari o'zi ayiradi).
--
-- Ta'siri:
--   * muzlatilgan kundagi davomat — doim "kelmadi" (ustoz belgilay olmaydi,
--     dars ochilganda bazaning o'zi qo'yadi) → davomat "to'liq" bo'ladi;
--   * "ketma-ket 3 dars kelmadi" nazorati va o'quvchi reytingi bu kunlarni
--     hisobga olmaydi;
--   * qayta hisob — oyning muzlatilgan qismi tugagach (har kecha cron),
--     har oy uchun bitta "Qayta hisob" yozuvi; bo'lmasa sababi `xato` da.
-- ============================================================

create table if not exists muzlatishlar (
  id            bigserial primary key,
  enrollment_id uuid not null references enrollments (id) on delete cascade,
  student_id    text not null references students (id) on delete cascade,
  group_id      text not null references groups (id) on delete cascade,
  dan           date not null,
  gacha         date not null,
  sabab         text not null,
  izoh          text,
  bekor         boolean not null default false,
  bekor_sabab   text,
  xato          text,          -- oxirgi qayta hisob xatosi (admin ko'radi)
  kiritdi       uuid default auth.uid(),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  check (gacha >= dan)
);

create index if not exists muzlatishlar_tez on muzlatishlar (group_id, student_id, dan, gacha) where not bekor;
create index if not exists muzlatishlar_yozilish on muzlatishlar (enrollment_id);

comment on table muzlatishlar is
  'Muzlatish (0149): to''lovi bor, sababli kelmayotgan o''quvchining guruhdagi o''qishi dan–gacha to''xtatiladi.';

alter table muzlatishlar enable row level security;
alter table muzlatishlar force row level security;

-- Yozish faqat funksiyalar orqali (security definer). O'qish: xodim — hammasi, ustoz — o'z guruhi.
drop policy if exists muzlatishlar_staff on muzlatishlar;
create policy muzlatishlar_staff on muzlatishlar for select to authenticated
  using (app_is_staff());
drop policy if exists muzlatishlar_ustoz on muzlatishlar;
create policy muzlatishlar_ustoz on muzlatishlar for select to authenticated
  using (app_teaches_group(group_id));


-- ------------------------------------------------------------
-- Shu kuni o'quvchi shu guruhda muzlatilganmi
-- ------------------------------------------------------------
create or replace function muzlatilgan_kun(p_group text, p_student text, p_sana date) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from muzlatishlar m
    where not m.bekor and m.group_id = p_group and m.student_id = p_student
      and p_sana between m.dan and m.gacha
  )
$$;
grant execute on function muzlatilgan_kun(text, text, date) to authenticated;


-- ------------------------------------------------------------
-- Davomat: muzlatilgan kunda doim "kelmadi"
-- ------------------------------------------------------------
create or replace function muzlatish_davomat() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_l lessons%rowtype;
begin
  select * into v_l from lessons where id = new.lesson_id;
  if found and muzlatilgan_kun(v_l.group_id, new.student_id, v_l.sana) then
    new.holat := 'kelmadi';
  end if;
  return new;
end;
$$;

drop trigger if exists attendance_muzlatish on attendance;
create trigger attendance_muzlatish before insert or update on attendance
  for each row execute function muzlatish_davomat();

-- Dars o'tkazildi deb belgilanganda muzlatilganlarga "kelmadi" o'zi qo'yiladi
create or replace function muzlatish_dars_ochildi() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.otkazildi then
    insert into attendance (lesson_id, student_id, holat)
    select new.id, m.student_id, 'kelmadi'
    from muzlatishlar m
    join enrollments e on e.id = m.enrollment_id and e.holat <> 'tugagan'
    where not m.bekor and m.group_id = new.group_id and new.sana between m.dan and m.gacha
    on conflict (lesson_id, student_id) do nothing;
  end if;
  return null;
end;
$$;

drop trigger if exists lessons_muzlatish on lessons;
create trigger lessons_muzlatish after insert or update of otkazildi on lessons
  for each row execute function muzlatish_dars_ochildi();


-- ------------------------------------------------------------
-- Qayta hisob: oyning muzlatilgan qismi tugagan bo'lsa — bitta tuzatish
-- ------------------------------------------------------------
create or replace function muzlatish_qayta_hisob(p_id bigint default null) returns int
language plpgsql security definer set search_path = public as $$
declare
  m       muzlatishlar%rowtype;
  r       record;
  v_soni  int := 0;
  v_xato  text;
  v_bugun date := bugun_toshkent();
begin
  if auth.uid() is not null and not app_is_admin() then
    raise exception 'Muzlatishni faqat admin, direktor yoki menejer boshqaradi.';
  end if;

  for m in
    select * from muzlatishlar
    where not bekor and (p_id is null or id = p_id) and dan < v_bugun
  loop
    v_xato := null;
    for r in
      select to_char(coalesce(l.kochirilgan_dan, l.sana), 'YYYY-MM') as davr,
             array_agg(l.id order by l.sana) as darslar
      from lessons l
      join attendance a on a.lesson_id = l.id and a.student_id = m.student_id and a.holat = 'kelmadi'
      where l.group_id = m.group_id and l.otkazildi
        and l.sana between m.dan and m.gacha
        and not exists (select 1 from tuzatish_darslar td
                        where td.enrollment_id = m.enrollment_id and td.lesson_id = l.id and not td.bekor)
      group by 1
    loop
      -- Oyning muzlatilgan qismi hali tugamagan — kutamiz (bir oyga bitta qayta hisob)
      continue when least(m.gacha,
        (to_date(r.davr || '-01', 'YYYY-MM-DD') + interval '1 month' - interval '1 day')::date) >= v_bugun;
      begin
        perform tuzatish_darslar_qosh(m.enrollment_id, r.davr, r.darslar,
                                      'Muzlatish #' || m.id || ': ' || m.sabab, 'keyingi_oy', false);
        v_soni := v_soni + 1;
      exception when others then
        v_xato := r.davr || ': ' || sqlerrm;
      end;
    end loop;
    update muzlatishlar set xato = v_xato, updated_at = now()
     where id = m.id and xato is distinct from v_xato;
  end loop;
  return v_soni;
end;
$$;
revoke execute on function muzlatish_qayta_hisob(bigint) from public, anon;
grant execute on function muzlatish_qayta_hisob(bigint) to authenticated, service_role;


-- ------------------------------------------------------------
-- Muzlatish qo'shish / muddatidan oldin tugatish / bekor qilish
-- ------------------------------------------------------------
create or replace function muzlatish_qosh(
  p_enrollment uuid, p_dan date, p_gacha date, p_sabab text, p_izoh text default null
) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  e      enrollments%rowtype;
  v_id   bigint;
  v_keldi text;
begin
  if auth.uid() is not null and not app_is_admin() then
    raise exception 'Muzlatishni faqat admin, direktor yoki menejer kiritadi.';
  end if;
  if nullif(trim(p_sabab), '') is null then
    raise exception 'Muzlatish sababini tanlang.';
  end if;
  if p_dan is null or p_gacha is null or p_gacha < p_dan then
    raise exception 'Sanalar noto''g''ri: "gacha" "dan"dan oldin bo''lmasin.';
  end if;

  select * into e from enrollments where id = p_enrollment for update;
  if not found then
    raise exception 'Yozilish topilmadi.';
  end if;
  if e.holat = 'tugagan' then
    raise exception 'Bu guruhdan chiqqan — muzlatib bo''lmaydi.';
  end if;
  if p_dan < e.boshlandi then
    raise exception 'Muzlatish guruhga qo''shilgan sanadan (%) oldin boshlanmaydi.', to_char(e.boshlandi, 'DD.MM.YYYY');
  end if;
  if exists (select 1 from muzlatishlar m where m.enrollment_id = p_enrollment and not m.bekor
             and daterange(m.dan, m.gacha, '[]') && daterange(p_dan, p_gacha, '[]')) then
    raise exception 'Bu sanalarda allaqachon muzlatish bor.';
  end if;

  -- O'tgan sanalarda darsga kelgan bo'lsa — muzlatib bo'lmaydi
  select string_agg(to_char(l.sana, 'DD.MM'), ', ' order by l.sana) into v_keldi
  from lessons l join attendance a on a.lesson_id = l.id and a.student_id = e.student_id
  where l.group_id = e.group_id and l.sana between p_dan and p_gacha and a.holat = 'keldi';
  if v_keldi is not null then
    raise exception 'O''quvchi % kuni darsga kelgan — muzlatish undan keyin boshlansin.', v_keldi;
  end if;

  insert into muzlatishlar (enrollment_id, student_id, group_id, dan, gacha, sabab, izoh)
  values (p_enrollment, e.student_id, e.group_id, p_dan, p_gacha, trim(p_sabab), nullif(trim(p_izoh), ''))
  returning id into v_id;

  -- O'tgan darslar: belgisiz qolganlarga "kelmadi"
  insert into attendance (lesson_id, student_id, holat, belgiladi)
  select l.id, e.student_id, 'kelmadi', auth.uid()
  from lessons l
  where l.group_id = e.group_id and l.otkazildi and l.sana between p_dan and p_gacha
  on conflict (lesson_id, student_id) do nothing;

  perform muzlatish_qayta_hisob(v_id);
  return v_id;
end;
$$;

create or replace function muzlatish_tugat(p_id bigint, p_qaytdi date) returns void
language plpgsql security definer set search_path = public as $$
declare
  m muzlatishlar%rowtype;
begin
  if auth.uid() is not null and not app_is_admin() then
    raise exception 'Muzlatishni faqat admin, direktor yoki menejer o''zgartiradi.';
  end if;
  select * into m from muzlatishlar where id = p_id and not bekor for update;
  if not found then
    raise exception 'Muzlatish topilmadi.';
  end if;
  if p_qaytdi is null or p_qaytdi <= m.dan then
    raise exception 'Qaytgan sana muzlatish boshlanishidan (%) keyin bo''lsin. Umuman kerak bo''lmasa — bekor qiling.', to_char(m.dan, 'DD.MM.YYYY');
  end if;
  if p_qaytdi > m.gacha then
    raise exception 'Muzlatish % da o''zi tugaydi.', to_char(m.gacha, 'DD.MM.YYYY');
  end if;
  update muzlatishlar set gacha = p_qaytdi - 1, updated_at = now() where id = p_id;
end;
$$;

create or replace function muzlatish_bekor(p_id bigint, p_sabab text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not app_is_admin() then
    raise exception 'Muzlatishni faqat admin, direktor yoki menejer o''zgartiradi.';
  end if;
  update muzlatishlar set bekor = true, bekor_sabab = nullif(trim(p_sabab), ''), updated_at = now()
   where id = p_id and not bekor;
  if not found then
    raise exception 'Muzlatish topilmadi.';
  end if;
end;
$$;

revoke execute on function muzlatish_qosh(uuid, date, date, text, text), muzlatish_tugat(bigint, date),
  muzlatish_bekor(bigint, text) from public, anon;
grant execute on function muzlatish_qosh(uuid, date, date, text, text), muzlatish_tugat(bigint, date),
  muzlatish_bekor(bigint, text) to authenticated;


-- ------------------------------------------------------------
-- Nazorat: "ketma-ket 3 dars kelmadi" — muzlatilgan kunlar kirmaydi
-- ------------------------------------------------------------
do $$
declare
  v_def  text := pg_get_functiondef('nazorat_yig()'::regprocedure);
  v_joy  text := 'where l.sana > v_bugun - 45';
begin
  if v_def like '%0149: muzlatish%' then
    return;
  end if;
  if position(v_joy in v_def) = 0 then
    raise exception '0149: nazorat_yig kutilgan ko''rinishda emas';
  end if;
  execute replace(v_def, v_joy,
    v_joy || ' /* 0149: muzlatish */ and not muzlatilgan_kun(l.group_id, a.student_id, l.sana)');
end $$;


-- ------------------------------------------------------------
-- O'quvchi reytingi: muzlatilgan darslar davomatga kirmaydi;
-- davr butunlay muzlatilgan bo'lsa test ham hisoblanmaydi
-- ------------------------------------------------------------
do $$
declare
  v_def  text := pg_get_functiondef('oquvchi_reyting_hisobla(bigint)'::regprocedure);
  v_joy1 text := 'left join attendance a on a.lesson_id = l.id and a.student_id = y.student_id';
  v_joy2 text := 'case when t.id is null then null';
begin
  if v_def like '%0149: muzlatish%' then
    return;
  end if;
  if position(v_joy1 in v_def) = 0 or position(v_joy2 in v_def) = 0 then
    raise exception '0149: oquvchi_reyting_hisobla kutilgan ko''rinishda emas';
  end if;
  v_def := replace(v_def, v_joy1,
    v_joy1 || ' /* 0149: muzlatish */ and not muzlatilgan_kun(l.group_id, y.student_id, l.sana)');
  v_def := replace(v_def, v_joy2, 'case when t.id is null or j.darslar = 0 then null');
  execute v_def;
end $$;


-- ------------------------------------------------------------
-- Har kecha 00:20 (Toshkent) — tugagan oy qismlari qayta hisoblanadi
-- ------------------------------------------------------------
create or replace function muzlatish_cron() returns int
language sql security definer set search_path = public as $$
  select muzlatish_qayta_hisob(null)
$$;
revoke execute on function muzlatish_cron() from public, anon, authenticated;
grant  execute on function muzlatish_cron() to service_role;

do $$
begin
  if to_regnamespace('cron') is null then
    raise notice 'pg_cron yo''q — muzlatish jadvali o''tkazib yuborildi (lokal).';
    return;
  end if;
  perform cron.unschedule(jobid) from cron.job where jobname = 'muzlatish-qayta-hisob';
  perform cron.schedule('muzlatish-qayta-hisob', '20 19 * * *', $c$select muzlatish_cron()$c$);
end $$;
