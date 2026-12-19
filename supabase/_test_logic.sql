-- Faqat LOKAL TEST. Bizneс-mantiq va RLS haqiqatan ishlayaptimi — tekshiradi.
\set ON_ERROR_STOP on
\pset pager off

-- ============================================================
--  1. Namuna ma'lumot
-- ============================================================

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'admin@wba.uz'),
  ('22222222-2222-2222-2222-222222222222', 'kassa@wba.uz'),
  ('33333333-3333-3333-3333-333333333333', 'diana@wba.uz'),
  ('44444444-4444-4444-4444-444444444444', 'oquvchi@wba.uz'),
  ('55555555-5555-5555-5555-555555555555', 'komila@wba.uz');

update profiles set rol = 'admin',     ism = 'Jamshid'  where id = '11111111-1111-1111-1111-111111111111';
update profiles set rol = 'qabulxona', ism = 'Kassa'    where id = '22222222-2222-2222-2222-222222222222';
update profiles set rol = 'ustoz',     ism = 'Diana'    where id = '33333333-3333-3333-3333-333333333333';
update profiles set rol = 'oquvchi',   ism = 'Amirxan'  where id = '44444444-4444-4444-4444-444444444444';
update profiles set rol = 'ustoz',     ism = 'Komila'   where id = '55555555-5555-5555-5555-555555555555';

insert into teachers (id, profile_id, ism) values
  ('U01', '33333333-3333-3333-3333-333333333333', 'Diana'),
  ('U02', '55555555-5555-5555-5555-555555555555', 'Komila Bozorova');

insert into groups (id, nom, subject_id, teacher_id, boshlanish, tugash, kun_turi, oylik_narx) values
  ('N01', 'Beginner', 'ingliz-tili', 'U01', '08:30', '10:00', 'toq',  650000),
  ('N02', 'IELTS',    'ingliz-tili', 'U02', '16:30', '18:00', 'juft', 800000);

insert into students (id, profile_id, fish, qoshilgan_sana) values
  ('S001', '44444444-4444-4444-4444-444444444444', 'Anvarbekov Amirxan', '2026-09-01'),
  ('S002', null, 'Muslima G''ayratova', '2026-09-01'),
  ('S003', null, 'Mohinur Anvarova',   '2026-09-01');

-- S001: tanishuv oyi chegirmasi — 1 oyga 100 000
insert into enrollments (student_id, group_id, boshlandi, chegirma_summa, chegirma_oy, chegirma_sabab) values
  ('S001', 'N01', '2026-09-01', 100000, 1, 'Tanishuv oyi');
-- S002: chegirmasiz
insert into enrollments (student_id, group_id, boshlandi) values
  ('S002', 'N01', '2026-09-01');
-- S003: ikki guruhda — dublikat ism muammosining testi
insert into enrollments (student_id, group_id, boshlandi) values
  ('S003', 'N01', '2026-09-01'),
  ('S003', 'N02', '2026-09-01');

-- ============================================================
--  2. Hisob-fakturalar
-- ============================================================

\echo '--- create_monthly_invoices(2026-09) ---'
select create_monthly_invoices('2026-09') as yaratildi;

\echo '--- takroriy chaqiruv dublikat yaratmasligi kerak (0) ---'
select create_monthly_invoices('2026-09') as yaratildi;

\echo '--- sentabr hisoblari ---'
select e.student_id, e.group_id, i.summa, i.chegirma
from invoices i join enrollments e on e.id = i.enrollment_id
where i.davr = '2026-09' order by e.student_id, e.group_id;

\echo '--- oktabr: S001 chegirmasi tugagan bo''lishi kerak (650000) ---'
select create_monthly_invoices('2026-10');
select e.student_id, i.summa, i.chegirma
from invoices i join enrollments e on e.id = i.enrollment_id
where i.davr = '2026-10' and e.student_id = 'S001';

-- ============================================================
--  3. To'lovlar va qarz
-- ============================================================

insert into payments (student_id, enrollment_id, sana, davr, summa, usul, qabul_qildi)
select 'S001', e.id, '2026-09-05', '2026-09', 550000, 'naqd',
       '22222222-2222-2222-2222-222222222222'
from enrollments e where e.student_id = 'S001';

\echo '--- balanslar (S001 sentabr to''lagan, oktabr qarz) ---'
select student_id, hisoblangan, chegirma, tolangan, qarz
from v_student_balance order by student_id;

\echo '--- qarzdorlar, eng kattadan ---'
select student_id, fish, qarz, guruhlar from v_qarzdorlar;

\echo '--- dashboard ---'
select oquvchilar, guruhlar, ustozlar, qarzdorlar, jami_qarz,
       tasdiqlanmagan_soni, tasdiqlanmagan_summa
from v_dashboard;

-- ============================================================
--  4. Darslar, davomat, WOBLR
-- ============================================================

\echo '--- generate_lessons: toq kun, 01–15 sentabr (du/chor/juma) ---'
select generate_lessons('N01', '2026-09-01', '2026-09-15') as darslar;

insert into attendance (lesson_id, student_id, holat, belgiladi)
select l.id, 'S001',
       case when extract(day from l.sana)::int % 3 = 0 then 'kelmadi' else 'keldi' end::attendance_status,
       '33333333-3333-3333-3333-333333333333'
from lessons l where l.group_id = 'N01';

insert into woblr (student_id, lesson_id, teacher_id, bergan_profile, ball, sabab)
select 'S001', l.id, 'U01', '33333333-3333-3333-3333-333333333333', 2, 'faollik'
from lessons l where l.group_id = 'N01' limit 3;

\echo '--- oylik davomat ---'
select student_id, davr, darslar, kelgan, foiz from v_attendance_monthly;

\echo '--- WOBLR balansi ---'
select student_id, jami_ball, sarflangan, balans from v_woblr_balance where jami_ball is not null or balans <> 0;

\echo '--- reyting ---'
select * from woblr_leaderboard();

-- ============================================================
--  5. To'lovni o'chirib bo'lmasligi
-- ============================================================

\echo '--- DELETE payments xato berishi KERAK ---'
do $$
begin
  delete from payments where student_id = 'S001';
  raise exception 'XATO: to''lov o''chirildi — trigger ishlamadi!';
exception
  when others then
    if sqlerrm like '%o''chirib bo''lmaydi%' then
      raise notice 'OK: to''lovni o''chirish to''sildi';
    else
      raise;
    end if;
end $$;

\echo '--- audit_log to''lganmi ---'
select jadval, amal, count(*) from audit_log group by jadval, amal order by jadval, amal;

-- ============================================================
--  6. RLS — har rol nimani ko'radi
-- ============================================================

\echo ''
\echo '=========== RLS: ADMIN ==========='
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select 'students' as jadval, count(*) from students
union all select 'payments', count(*) from payments
union all select 'audit_log', count(*) from audit_log
union all select 'invoices', count(*) from invoices;

\echo '=========== RLS: QABULXONA (audit_log = 0 bo''lishi kerak) ==========='
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select 'students' as jadval, count(*) from students
union all select 'payments', count(*) from payments
union all select 'audit_log', count(*) from audit_log
union all select 'invoices', count(*) from invoices;

\echo '--- qabulxona to''lovni tasdiqlay olmasligi kerak (0 qator) ---'
with u as (update payments set tasdiqlangan = true where student_id = 'S001' returning 1)
select count(*) as ozgargan from u;

\echo '=========== RLS: USTOZ Diana (N01) — 3 o''quvchi, 0 to''lov ==========='
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
select 'students' as jadval, count(*) from students
union all select 'payments', count(*) from payments
union all select 'groups', count(*) from groups
union all select 'woblr', count(*) from woblr;

\echo '=========== RLS: USTOZ Komila (N02) — faqat S003 ==========='
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';
select id, fish from students order by id;

\echo '=========== RLS: O''QUVCHI S001 — faqat o''zi ==========='
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';
select 'students' as jadval, count(*) from students
union all select 'payments', count(*) from payments
union all select 'invoices', count(*) from invoices
union all select 'attendance', count(*) from attendance;

\echo '--- o''quvchi reytingni ko''ra oladi (funksiya orqali) ---'
select count(*) as reyting_qatorlari from woblr_leaderboard();

\echo '--- o''quvchi boshqa o''quvchini o''zgartira olmasligi kerak (0 qator) ---'
with u as (update students set fish = 'BUZILDI' where id = 'S002' returning 1)
select count(*) as ozgargan from u;

reset role;

-- ============================================================
--  7. DIREKTOR · ikki bosqichli chegirma · dam olish guruhi
-- ============================================================

-- Oldingi bo'limdagi "kim kirgan" belgisi reset role dan keyin ham qoladi.
-- Sozlash superuser nomidan bo'lsin (Supabase'da ham shunday: auth.uid() bo'sh).
reset request.jwt.claim.sub;

insert into auth.users (id, email) values
  ('66666666-6666-6666-6666-666666666666', 'farrux@wba.uz');
update profiles set rol = 'direktor', ism = 'Farrux'
  where id = '66666666-6666-6666-6666-666666666666';

-- Farrux direktor ham, ustoz ham — bitta odam, ikki rol
insert into teachers (id, profile_id, ism) values
  ('U03', '66666666-6666-6666-6666-666666666666', 'Farrux');

insert into groups (id, nom, subject_id, teacher_id, boshlanish, tugash, kun_turi, oylik_narx) values
  ('N03', 'Matematika', 'matematika', 'U03', '10:00', '11:30', 'dam_olish', 650000);

insert into students (id, fish, qoshilgan_sana) values
  ('S004', 'Boymuradov Abubakir', '2026-09-01');

-- Direktor qoidasi: 400 000 to'lagan -> 1 oy 250 000 chegirma,
-- keyin 50 000 DOIMIY (necha oy ko'rsatilmagan)
insert into enrollments
  (student_id, group_id, boshlandi, chegirma_summa, chegirma_oy,
   chegirma2_summa, chegirma2_oy, chegirma_sabab)
values
  ('S004', 'N03', '2026-09-01', 250000, 1, 50000, null, '400 000 to''lagan');

select create_monthly_invoices('2026-09');
select create_monthly_invoices('2026-10');
select create_monthly_invoices('2026-11');

\echo '--- S004: sentabr 400 000, keyingi oylar 600 000 (2-bosqich doimiy) ---'
select i.davr, i.summa, i.chegirma
from invoices i join enrollments e on e.id = i.enrollment_id
where e.student_id = 'S004' order by i.davr;

\echo '--- dam olish guruhi: faqat shanba va yakshanba (4 ta dars) ---'
select generate_lessons('N03', '2026-09-01', '2026-09-14') as darslar;
select to_char(sana, 'Dy DD.MM') as kun from lessons where group_id = 'N03' order by sana;

-- ── Tasdiq: imzo faqat direktorda ──
set role authenticated;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
\echo '--- ADMIN tasdiqlay olmasligi KERAK ---'
do $$
begin
  update payments set tasdiqlangan = true where student_id = 'S001';
  raise exception 'XATO: admin tasdiqladi — trigger ishlamadi!';
exception
  when others then
    if sqlerrm like '%faqat direktor%' then
      raise notice 'OK: admin tasdiqlay olmadi';
    else
      raise;
    end if;
end $$;

set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
\echo '--- DIREKTOR tasdiqlaydi (1 qator) ---'
with u as (update payments set tasdiqlangan = true where student_id = 'S001' returning 1)
select count(*) as tasdiqlandi from u;

\echo '--- imzo va vaqt o''z-o''zidan yozilgan bo''lishi kerak ---'
select tasdiqlangan,
       tasdiqladi is not null        as imzo_bor,
       tasdiqlangan_vaqt is not null as vaqt_bor
from payments where student_id = 'S001';

\echo '--- direktor ustoz sifatida o''z darsiga davomat qo''ya oladi ---'
with d as (
  insert into attendance (lesson_id, student_id, holat, belgiladi)
  select l.id, 'S004', 'keldi', '66666666-6666-6666-6666-666666666666'
  from lessons l where l.group_id = 'N03' order by l.sana limit 1
  returning 1
)
select count(*) as belgilandi from d;

\echo '--- ustoz Diana boshqa guruhning darsiga TEGA OLMASLIGI kerak ---'
-- Ikki qatlam himoya: darsni ham ko'rmaydi (SELECT hech narsa qaytarmaydi),
-- ko'rgan taqdirda ham INSERT siyosati o'tkazmaydi.
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
do $$
declare v_soni int;
begin
  begin
    insert into attendance (lesson_id, student_id, holat, belgiladi)
    select l.id, 'S004', 'keldi', '33333333-3333-3333-3333-333333333333'
    from lessons l where l.group_id = 'N03' order by l.sana limit 1;
    get diagnostics v_soni = row_count;
    if v_soni = 0 then
      raise notice 'OK: begona guruhning darsi ko''rinmadi, hech narsa yozilmadi';
    else
      raise exception 'XATO: begona guruhga % qator davomat yozildi!', v_soni;
    end if;
  exception
    when insufficient_privilege or check_violation then
      raise notice 'OK: RLS begona guruhga yozishga ruxsat bermadi';
  end;
end $$;

-- ============================================================
--  8. DAVOMAT EKRANI — bitta amalda saqlash
-- ============================================================

set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';

\echo '--- davomat_saqla: dars ochiladi, belgi va ball birga yoziladi ---'
select davomat_saqla(
  'N03', current_date,
  jsonb_build_object('S004', 'keldi'),
  jsonb_build_object('S004', 2)
) as natija;

\echo '--- qayta saqlash: belgi yangilanadi, BALL IKKILANMAYDI ---'
select davomat_saqla(
  'N03', current_date,
  jsonb_build_object('S004', 'kelmadi'),
  jsonb_build_object('S004', 3)
) as natija;

select a.holat as davomat, (select sum(ball) from woblr w where w.lesson_id = a.lesson_id) as ball
from attendance a
join lessons l on l.id = a.lesson_id
where l.group_id = 'N03' and l.sana = current_date and a.student_id = 'S004';

\echo '--- ball 0 qilinsa yozuv o''chadi ---'
select davomat_saqla('N03', current_date, jsonb_build_object('S004', 'keldi'), jsonb_build_object('S004', 0));
select count(*) as ball_yozuvlari from woblr w
join lessons l on l.id = w.lesson_id
where l.group_id = 'N03' and l.sana = current_date;

\echo '--- server nomidan (auth.uid() bo''sh) davomat yozilishi kerak (0013) ---'
reset role;
reset request.jwt.claim.sub;
select davomat_saqla('N03', current_date, jsonb_build_object('S004', 'kelmadi')) -> 'davomat' as server_yozdi;
set role authenticated;
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';

\echo '--- begona guruhga saqlashga urinish XATO berishi kerak ---'
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
do $$
begin
  perform davomat_saqla('N03', current_date, jsonb_build_object('S004', 'keldi'));
  raise exception 'XATO: begona guruhga davomat saqlandi!';
exception
  when others then
    if sqlerrm like '%huquqingiz yo%' then
      raise notice 'OK: begona guruhga saqlashga ruxsat berilmadi';
    else
      raise;
    end if;
end $$;

\echo '--- kelasi kunga davomat qo''yib bo''lmasligi kerak ---'
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
do $$
begin
  perform davomat_saqla('N03', current_date + 1, jsonb_build_object('S004', 'keldi'));
  raise exception 'XATO: kelasi kunga davomat yozildi!';
exception
  when others then
    if sqlerrm like '%Kelasi kunga%' then
      raise notice 'OK: kelasi kun to''sildi';
    else
      raise;
    end if;
end $$;

reset role;

-- ============================================================
--  9. ROL XAVFSIZLIGI — o'zini admin qilib ro'yxatdan o'tolmasin
-- ============================================================

\echo '--- user_metadata da rol=admin yozgan odam OQUVCHI bo''lishi kerak ---'
insert into auth.users (id, email, raw_user_meta_data) values
  ('77777777-7777-7777-7777-777777777777', 'buzgunchi@example.com',
   '{"ism": "Buzg''unchi", "rol": "admin"}');
select ism, rol from profiles where id = '77777777-7777-7777-7777-777777777777';

\echo '--- profilga email ham ko''chirilgan bo''lishi kerak (0012) ---'
select email, rol from profiles where id = '77777777-7777-7777-7777-777777777777';

\echo '--- app_metadata (faqat server yozadi) dagi rol qabul qilinadi ---'
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('88888888-8888-8888-8888-888888888888', 'yangi.ustoz@wba.uz',
   '{"ism": "Yangi ustoz"}', '{"rol": "ustoz"}');
select ism, rol from profiles where id = '88888888-8888-8888-8888-888888888888';

do $$
begin
  if (select rol from profiles where id = '77777777-7777-7777-7777-777777777777') <> 'oquvchi' then
    raise exception 'XATO: user_metadata orqali rol olib bo''lindi!';
  end if;
  if (select rol from profiles where id = '88888888-8888-8888-8888-888888888888') <> 'ustoz' then
    raise exception 'XATO: app_metadata dagi rol qabul qilinmadi';
  end if;
  raise notice 'OK: rolni faqat server bera oladi';
end $$;

-- ============================================================
--  10. BOSHQARUV AMALLARI (0010)
-- ============================================================

set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin

\echo '--- keyingi_id: S004 dan keyin S005 bo''lishi kerak ---'
select keyingi_id('students', 'S') as keyingi;

\echo '--- oquvchi_qosh: 1-avgustdan, 50 000 DOIMIY chegirma bilan ---'
select oquvchi_qosh(jsonb_build_object(
  'fish', 'Yangi O''quvchi', 'shaxsiy_tel', '+998901234567',
  'group_id', 'N01', 'boshlandi', '2026-08-01',
  'chegirma_summa', 50000, 'chegirma_oy', ''
)) as yangi_id;

\echo '--- o''tgan oylar ham hisoblangan bo''lishi kerak (avgust + sentabr, har biri 600 000) ---'
select i.davr, i.summa, i.chegirma
from invoices i join enrollments e on e.id = i.enrollment_id
where e.student_id = 'S005' order by i.davr;

\echo '--- ikkinchi marta shu guruhga biriktirish XATO berishi kerak ---'
do $$
begin
  perform guruhga_biriktir('S005', 'N01', '2026-09-01');
  raise exception 'XATO: o''quvchi bir guruhga ikki marta biriktirildi!';
exception when others then
  if sqlerrm like '%allaqachon o''qiyapti%' then
    raise notice 'OK: takroriy biriktirish to''sildi';
  else raise; end if;
end $$;

\echo '--- guruhdan chiqarish: holat tugagan, keyingi oylar hisobdan olinadi ---'
select guruhdan_chiqar(
  (select id from enrollments where student_id = 'S005' and group_id = 'N01'),
  '2026-08-20'
);
select e.holat, e.tugadi, (select count(*) from invoices i where i.enrollment_id = e.id) as hisoblar
from enrollments e where e.student_id = 'S005';

\echo '--- probniy: guruhsiz "doimiy" qilib bo''lmaydi ---'
insert into leads (id, ism, telefon, holat) values
  ('aaaaaaaa-0000-0000-0000-000000000001', 'Guruhsiz Bola', '+998900000001', 'yangi'),
  ('aaaaaaaa-0000-0000-0000-000000000002', 'Probniy Bola',  '+998900000002', 'yangi');
update leads set group_id = 'N02', sinov_sana = '2026-09-15'
 where id = 'aaaaaaaa-0000-0000-0000-000000000002';

do $$
begin
  perform probniy_doimiy('aaaaaaaa-0000-0000-0000-000000000001');
  raise exception 'XATO: guruhsiz probniy o''quvchi qilindi!';
exception when others then
  if sqlerrm like '%Guruh tanlanmagan%' then
    raise notice 'OK: guruhsiz probniy o''tkazilmadi';
  else raise; end if;
end $$;

\echo '--- probniy -> doimiy: o''quvchi + qatnashuv + holat yozildi ---'
select probniy_doimiy('aaaaaaaa-0000-0000-0000-000000000002') as oquvchi_id;
select l.holat, l.student_id, s.fish, s.shaxsiy_tel, e.group_id
from leads l
join students s on s.id = l.student_id
join enrollments e on e.student_id = s.id
where l.id = 'aaaaaaaa-0000-0000-0000-000000000002';

\echo '--- tushum_hisobot: sentabr ---'
select r ->> 'tushum' as tushum, r ->> 'soni' as tolovlar,
       r -> 'davomat' as davomat, r -> 'darslar' as darslar, r -> 'probniy' as probniy
from (select tushum_hisobot('2026-09-01', '2026-09-30') as r) x;

\echo '--- ustoz o''quvchi qo''sha olmasligi kerak ---'
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
do $$
begin
  perform oquvchi_qosh(jsonb_build_object('fish', 'Begona'));
  raise exception 'XATO: ustoz o''quvchi qo''shdi!';
exception when others then
  if sqlerrm like '%huquqingiz yo%' then
    raise notice 'OK: ustozga o''quvchi qo''shish yopiq';
  else raise; end if;
end $$;

\echo '--- ustoz hisobotda pulni ko''rmasligi kerak (tushum 0) ---'
select tushum_hisobot('2026-09-01', '2026-09-30') ->> 'tushum' as ustoz_korgan_tushum;
do $$
begin
  -- 0135: tezkor yo'l (RLS'siz) faqat xodimga; ustoz avvalgidek RLS bilan — pulni ko'rmaydi
  if coalesce((tushum_hisobot('2026-09-01', '2026-09-30') ->> 'tushum')::numeric, 0) <> 0 then
    raise exception 'XATO: ustoz tushum_hisobot orqali pulni ko''rdi (RLS chetlab o''tildi)!';
  end if;
  begin
    perform tushum_hisobot_tez('2026-09-01', '2026-09-30');
    raise exception 'XATO: ustoz tezkor hisobotga kirdi!';
  exception when others then
    if sqlerrm like '%faqat xodimlar uchun%' then
      raise notice 'OK: ustoz tezkor hisobotga kira olmaydi, RLS saqlangan';
    else raise; end if;
  end;
end $$;

reset role;

-- ============================================================
--  11. DIREKTOR ROLI HIMOYASI (0011)
-- ============================================================

set role authenticated;

\echo '--- admin O''ZINI direktor qila olmasligi kerak ---'
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$
begin
  update profiles set rol = 'direktor' where id = '11111111-1111-1111-1111-111111111111';
  raise exception 'XATO: admin o''zini direktor qildi!';
exception when others then
  if sqlerrm like '%O''z rolingizni%' then raise notice 'OK: o''z rolini o''zgartirish to''sildi';
  else raise; end if;
end $$;

\echo '--- admin BOSHQANI direktor qila olmasligi kerak ---'
do $$
begin
  update profiles set rol = 'direktor' where id = '22222222-2222-2222-2222-222222222222';
  raise exception 'XATO: admin boshqaga direktor rolini berdi!';
exception when others then
  if sqlerrm like '%faqat direktor%' then raise notice 'OK: direktor rolini admin bera olmadi';
  else raise; end if;
end $$;

\echo '--- admin oddiy rolni o''zgartira oladi (qabulxona -> ustoz -> qabulxona) ---'
update profiles set rol = 'ustoz' where id = '22222222-2222-2222-2222-222222222222';
update profiles set rol = 'qabulxona' where id = '22222222-2222-2222-2222-222222222222';
select ism, rol from profiles where id = '22222222-2222-2222-2222-222222222222';

\echo '--- direktor boshqaga direktor rolini bera oladi va qaytarib oladi ---'
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
update profiles set rol = 'direktor' where id = '22222222-2222-2222-2222-222222222222';
update profiles set rol = 'qabulxona' where id = '22222222-2222-2222-2222-222222222222';
select ism, rol from profiles where id = '22222222-2222-2222-2222-222222222222';

reset role;

-- ============================================================
--  12. CHEGIRMANI TAHRIRLASH (0014)
-- ============================================================

set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin

\echo '--- S004: 250 000 x1 oy -> 50 000 doimiy edi. Endi 100 000 DOIMIY: hamma oy 550 000 ---'
select chegirma_ozgartir(
  (select id from enrollments where student_id = 'S004' and group_id = 'N03'),
  jsonb_build_object('chegirma_summa', 100000, 'chegirma_oy', '', 'chegirma_sabab', 'direktor qarori')
) as ozgardi;
select i.davr, i.summa, i.chegirma from invoices i
join enrollments e on e.id = i.enrollment_id where e.student_id = 'S004' order by i.davr;

\echo '--- chegirma olib tashlandi: to''liq narx 650 000 ---'
select chegirma_ozgartir(
  (select id from enrollments where student_id = 'S004' and group_id = 'N03'),
  jsonb_build_object('chegirma_summa', 0)
) as ozgardi;
select i.davr, i.summa, i.chegirma from invoices i
join enrollments e on e.id = i.enrollment_id where e.student_id = 'S004' order by i.davr;

\echo '--- ustoz chegirmani o''zgartira olmasligi kerak ---'
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
do $$
begin
  perform chegirma_ozgartir((select id from enrollments where student_id = 'S001' limit 1), '{"chegirma_summa": 999}');
  raise exception 'XATO: ustoz chegirma berdi!';
exception when others then
  if sqlerrm like '%huquqingiz yo%' then raise notice 'OK: ustozga chegirma yopiq';
  else raise; end if;
end $$;

reset role;

-- ============================================================
--  13. PANELLAR (0020): foiz, keyingi darslar, reyting, Q5
-- ============================================================

reset request.jwt.claim.sub;

\echo '--- kelajakdagi dars foizga kirmaydi, o''tgani kiradi ---'
do $$
declare
  v_oldin int;
  v_keyin int;
  v_dars  uuid;
begin
  select coalesce(sum(darslar), 0) into v_oldin from v_attendance_monthly where student_id = 'S001';

  insert into lessons (group_id, sana, otkazildi) values ('N01', bugun_toshkent() + 7, true)
  on conflict (group_id, sana) do update set otkazildi = true
  returning id into v_dars;
  insert into attendance (lesson_id, student_id, holat) values (v_dars, 'S001', 'kelmadi')
  on conflict (lesson_id, student_id) do update set holat = 'kelmadi';

  select coalesce(sum(darslar), 0) into v_keyin from v_attendance_monthly where student_id = 'S001';
  if v_keyin <> v_oldin then
    raise exception 'XATO: kelajakdagi dars foizga kirdi (% -> %)', v_oldin, v_keyin;
  end if;
  raise notice 'OK: kelajakdagi dars sanalmadi';

  insert into lessons (group_id, sana, otkazildi) values ('N01', bugun_toshkent() - 400, true)
  returning id into v_dars;
  insert into attendance (lesson_id, student_id, holat) values (v_dars, 'S001', 'keldi');

  select coalesce(sum(darslar), 0) into v_keyin from v_attendance_monthly where student_id = 'S001';
  if v_keyin <> v_oldin + 1 then
    raise exception 'XATO: o''tgan dars sanalmadi (% -> %)', v_oldin, v_keyin;
  end if;
  raise notice 'OK: o''tgan dars sanaldi';
end $$;

set role authenticated;

\echo '--- keyingi_darslar: jadvaldan, faqat o''ziniki ---'
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare
  v_soni  int;
  v_yomon int;
begin
  select count(*), count(*) filter (where not dars_kunimi('toq', sana) or sana < bugun_toshkent())
    into v_soni, v_yomon
  from keyingi_darslar('S001', 5);
  if v_soni <> 5 or v_yomon <> 0 then
    raise exception 'XATO: keyingi_darslar % ta qaytardi, % tasi noto''g''ri kun', v_soni, v_yomon;
  end if;
  raise notice 'OK: keyingi 5 dars toq kunlarda, bugundan boshlab';

  select count(*) into v_soni from keyingi_darslar('S002', 5);
  if v_soni <> 0 then
    raise exception 'XATO: o''quvchi begona o''quvchining darslarini ko''rdi';
  end if;
  raise notice 'OK: begona o''quvchining darslari yopiq';
end $$;

\echo '--- reyting (Q6): o''quvchi markaz va o''z fanini ko''radi, boshqasini yo''q ---'
do $$
begin
  perform * from woblr_leaderboard();
  perform * from woblr_leaderboard(p_fan => 'ingliz-tili');
  perform * from woblr_leaderboard(p_group => 'N01');
  raise notice 'OK: markaz, o''z fani va o''z guruhi ochiq';

  begin
    perform * from woblr_leaderboard(p_fan => 'matematika');
    raise exception 'XATO: o''quvchi boshqa fan reytingini ko''rdi!';
  exception when others then
    if sqlerrm like '%fan reytingini%' then raise notice 'OK: boshqa fan yopiq';
    else raise; end if;
  end;

  begin
    perform * from woblr_leaderboard(p_group => 'N02');
    raise exception 'XATO: o''quvchi begona guruh reytingini ko''rdi!';
  exception when others then
    if sqlerrm like '%guruh reytingini%' then raise notice 'OK: begona guruh yopiq';
    else raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana (N01)
do $$
begin
  perform * from woblr_leaderboard(p_fan => 'ingliz-tili');
  raise notice 'OK: ustoz o''z fanini ko''radi';
  begin
    perform * from woblr_leaderboard(p_group => 'N02');
    raise exception 'XATO: ustoz begona guruh reytingini ko''rdi!';
  exception when others then
    if sqlerrm like '%guruh reytingini%' then raise notice 'OK: ustozga begona guruh yopiq';
    else raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
select count(*) >= 0 as admin_matematika_ochiq from woblr_leaderboard(p_fan => 'matematika');

\echo '--- Q5: ustoz o''tgan kunni saqlay olmaydi, admin saqlaydi ---'
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana
do $$
begin
  perform davomat_saqla('N01', bugun_toshkent(), jsonb_build_object('S001', 'keldi'));
  raise notice 'OK: ustoz bugungi darsni saqladi';
  begin
    perform davomat_saqla('N01', bugun_toshkent() - 1, jsonb_build_object('S001', 'keldi'));
    raise exception 'XATO: ustoz o''tgan kun davomatini o''zgartirdi!';
  exception when others then
    if sqlerrm like '%faqat admin%' then raise notice 'OK: o''tgan kun ustozga yopiq';
    else raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
select davomat_saqla('N01', bugun_toshkent() - 1, jsonb_build_object('S001', 'kelmadi')) -> 'davomat' as admin_otgan_kun;

reset role;

-- ============================================================
--  14. TELEGRAM (0021): ulanish, token, huquq, auditoriya
-- ============================================================

reset request.jwt.claim.sub;

\echo '--- tel9: har xil yozilgan raqam bir xil bo''ladi ---'
select tel9('+998-90-111-22-33') = '901112233' and tel9('90 111 22 33') = '901112233'
   and tel9('998901112233') = '901112233' and tel9('12345') is null as tel9_togri;

update students set ota_tel = '+998-90-111-22-33' where id = 'S001';
update students set shaxsiy_tel = '93 000 00 02', ota_tel = '+998 93 000 00 02' where id = 'S002';
update teachers set telefon = '(90) 777-88-99' where id = 'U01';

\echo '--- telefon: ota-ona, o''quvchi (o''z raqami ota-ona bo''lib qo''shilmaydi), ustoz ---'
do $$
declare v text;
begin
  select string_agg(kim || ':' || ism, ', ' order by kim) into v from telegram_ula_telefon('+998901112233', 1001, 'Ota');
  if v is distinct from 'ota_ona:Anvarbekov Amirxan' then raise exception 'XATO: ota-ona ulanmadi: %', v; end if;

  select string_agg(kim, ',' order by kim) into v from telegram_ula_telefon('998930000002', 1002, 'Muslima');
  if v is distinct from 'oquvchi' then raise exception 'XATO: o''quvchi o''z raqami bilan: %', v; end if;

  select string_agg(kim, ',') into v from telegram_ula_telefon('907778899', 1003, 'Diana');
  if v is distinct from 'ustoz' then raise exception 'XATO: ustoz ulanmadi: %', v; end if;

  select count(*)::text into v from telegram_ula_telefon('+998 99 999 99 99', 1004, 'Begona');
  if v <> '0' then raise exception 'XATO: begona raqam ulandi'; end if;

  -- qayta ulash ikkilantirmaydi
  perform telegram_ula_telefon('+998901112233', 1001, 'Ota');
  if (select count(*) from telegram_ulanish where chat_id = 1001) <> 1 then raise exception 'XATO: ulanish ikkilandi'; end if;
  raise notice 'OK: telefon bilan ulash to''g''ri';
end $$;

set role authenticated;

\echo '--- token: o''quvchi saytda oladi, bot bir marta ishlatadi ---'
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
create temp table _tok as select telegram_token_ol() as t;

\echo '--- oddiy foydalanuvchi ulash funksiyasini chaqira olmaydi ---'
do $$
begin
  perform telegram_ula_telefon('+998901112233', 5555, 'buzg''unchi');
  raise exception 'XATO: authenticated telefon bilan ulay oldi!';
exception when insufficient_privilege then raise notice 'OK: ulash faqat serverga';
end $$;

\echo '--- o''quvchi faqat o''z ulanishlarini ko''radi ---'
select count(*) = 0 as begona_korinmaydi from telegram_ulanish where student_id <> 'S001';

reset role;
do $$
declare v text; t text := (select t from _tok);
begin
  select string_agg(kim || ':' || ism, ',') into v from telegram_ula_token(t, 2002, 'Amirxan');
  if v not like '%oquvchi:Anvarbekov Amirxan%' then raise exception 'XATO: token bilan ulanmadi: %', v; end if;
  select count(*)::text into v from telegram_ula_token(t, 2003, 'Ikkinchi');
  if v <> '0' then raise exception 'XATO: token ikki marta ishladi'; end if;
  raise notice 'OK: token bir martalik';
end $$;

set role authenticated;

\echo '--- auditoriya: admin ko''radi, ustoz yo''q ---'
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
select kim, nishon, chat_id is not null as ulangan
from elon_oluvchilar(array['ota_ona'], '{"guruh":"N01"}') order by nishon, chat_id;

do $$
begin
  if not exists (select 1 from elon_oluvchilar(array['ota_ona'], '{}') where nishon = 'S001' and chat_id = 1001) then
    raise exception 'XATO: ulangan ota-ona auditoriyada yo''q';
  end if;
  if exists (select 1 from elon_oluvchilar(array['ustoz'], '{"qarzdor":true}')) then
    raise exception 'XATO: qarzdor filtri ustozni qo''shdi';
  end if;
  raise notice 'OK: auditoriya to''g''ri';
end $$;

insert into elonlar (turi, matn, kimga) values ('majlis', 'Sinov', array['ustoz']) returning id, yaratdi is not null as yaratdi_bor;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  perform * from elon_oluvchilar(array['oquvchi'], '{}');
  raise exception 'XATO: ustoz auditoriyani ko''rdi!';
exception when others then
  if sqlerrm like '%huquqingiz yo%' then raise notice 'OK: auditoriya faqat adminga';
  else raise; end if;
end $$;
do $$
begin
  insert into elonlar (matn, kimga) values ('ustozdan', array['oquvchi']);
  raise exception 'XATO: ustoz e''lon yozdi!';
exception when insufficient_privilege or check_violation then raise notice 'OK: e''lonni faqat admin yozadi';
end $$;

reset role;

\echo '--- 0028: guruh kunlari, jurnal katagi, woblar ---'
reset request.jwt.claim.sub;
-- NX — haftaning hamma kuni: bugun har doim dars kuni
insert into groups (id, nom, teacher_id, boshlanish, tugash, oylik_narx, kunlar)
values ('NX', 'Jurnal sinovi', 'U01', '10:00', '11:30', 650000, '{7,1,2,3,4,5,6}');
insert into enrollments (student_id, group_id, boshlandi) values ('S003', 'NX', '2026-01-01');

do $$
begin
  if (select kunlar from groups where id = 'N02') <> '{2,4,6}'::smallint[] then
    raise exception 'XATO: juft guruh kunlari {2,4,6} emas';
  end if;
  if (select kun_turi from groups where id = 'NX') <> 'har_kuni' then
    raise exception 'XATO: 7 kunlik guruh kun_turi har_kuni emas';
  end if;
  update groups set kunlar = '{2,4,6}' where id = 'NX';
  if (select kun_turi from groups where id = 'NX') <> 'juft' then
    raise exception 'XATO: kunlar {2,4,6} → kun_turi juft bo''lmadi';
  end if;
  update groups set kunlar = '{1,2,3,4,5,6,7}' where id = 'NX';
  raise notice 'OK: kunlar ↔ kun_turi mos';
end $$;

set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana (NX ustozi)
do $$
begin
  if davomat_belgila('NX', bugun_toshkent(), '{"S003":"keldi"}') <> 1 then
    raise exception 'XATO: ustoz bugungi katakni saqlay olmadi';
  end if;
  if woblar_ber('NX', 'S003', 3) <> 3 or woblar_ber('NX', 'S003', 2) <> 5 then
    raise exception 'XATO: woblar_ber bugungi jamini noto''g''ri qaytardi';
  end if;
  begin
    perform davomat_belgila('NX', bugun_toshkent() - 1, '{"S003":"kelmadi"}');
    raise exception 'XATO: ustoz o''tgan kunni tuzatdi!';
  exception when others then
    if sqlerrm not like '%faqat admin%' then raise; end if;
  end;
  begin
    perform davomat_belgila('N02', bugun_toshkent(), '{"S001":"keldi"}');
    raise exception 'XATO: ustoz boshqa guruhga davomat qo''ydi!';
  exception when others then
    if sqlerrm not like '%huquqingiz yo%' then raise; end if;
  end;
  raise notice 'OK: ustoz — faqat o''z guruhi va faqat bugun';
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  if davomat_belgila('NX', bugun_toshkent() - 1, '{"S003":"kelmadi"}') <> 1 then
    raise exception 'XATO: admin o''tgan kunni tuzata olmadi';
  end if;
  begin
    perform davomat_belgila('NX', bugun_toshkent() + 1, '{"S003":"keldi"}');
    raise exception 'XATO: kelajak kunga davomat qo''yildi!';
  exception when others then
    if sqlerrm not like '%Kelasi kun%' then raise; end if;
  end;
  -- eski forma bo'sh ballar bilan saqlasa jurnal woblari o'chmasin
  perform davomat_saqla('NX', bugun_toshkent(), '{"S003":"keldi"}');
  if (select sum(ball) from woblr w join lessons l on l.id = w.lesson_id
      where l.group_id = 'NX' and l.sana = bugun_toshkent()) <> 5 then
    raise exception 'XATO: davomat_saqla jurnal woblarini o''chirdi';
  end if;
  -- null — belgini olib tashlaydi
  perform davomat_belgila('NX', bugun_toshkent(), '{"S003":null}');
  if exists (select 1 from attendance a join lessons l on l.id = a.lesson_id
             where l.group_id = 'NX' and l.sana = bugun_toshkent()) then
    raise exception 'XATO: null belgi o''chmadi';
  end if;
  raise notice 'OK: admin — o''tgan kun, kelajak yopiq, woblar saqlanadi';
end $$;

reset role;

\echo '--- 0029: tuzatishlar — faqat shu oydan ayiriladi ---'
reset request.jwt.claim.sub;
insert into enrollments (student_id, group_id, boshlandi) values ('S002', 'NX', '2026-09-01');

set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  perform tuzatish_qosh((select id from enrollments where student_id = 'S002' and group_id = 'NX'), '2026-09', 100000, 'kasal');
  raise exception 'XATO: ustoz tuzatish kiritdi!';
exception when others then
  if sqlerrm not like '%faqat admin%' then raise; end if;   -- 0148: matn "Qayta hisobni faqat admin, direktor yoki menejer…"
  raise notice 'OK: tuzatish faqat admin/direktorga';
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare
  v_e  uuid := (select id from enrollments where student_id = 'S002' and group_id = 'NX');
  v_t  bigint;
  v_09 numeric;
  v_10 numeric;
begin
  perform yozilish_hisoblari(v_e);
  v_t := tuzatish_qosh(v_e, '2026-09', 150000, 'kasal, 3 dars');
  -- kelajak oyga oldindan: hisob-faktura hali yo'q, yaratilganda ayiriladi
  perform tuzatish_qosh(v_e, '2030-01', 50000, 'oldindan');

  select summa into v_09 from invoices where enrollment_id = v_e and davr = '2026-09';
  if v_09 <> 500000 then raise exception 'XATO: 2026-09 = % (500000 kutilgan)', v_09; end if;
  select summa into v_10 from invoices where enrollment_id = v_e and davr = '2026-10';
  if v_10 is not null and v_10 <> 650000 then raise exception 'XATO: tuzatish boshqa oyga tegdi: %', v_10; end if;

  insert into invoices (enrollment_id, davr, summa, chegirma) values (v_e, '2030-01', 650000, 0);
  if (select summa from invoices where enrollment_id = v_e and davr = '2030-01') <> 600000 then
    raise exception 'XATO: kelajak oy yaratilganda tuzatish ayirilmadi';
  end if;

  perform chegirma_ozgartir(v_e, '{"chegirma_summa":"50000"}');
  if (select summa from invoices where enrollment_id = v_e and davr = '2026-09') <> 450000 then
    raise exception 'XATO: chegirma + tuzatish noto''g''ri';
  end if;

  perform tuzatish_bekor(v_t, 'xato kiritildi');
  if (select summa from invoices where enrollment_id = v_e and davr = '2026-09') <> 600000 then
    raise exception 'XATO: bekor qilingan tuzatish qaytmadi';
  end if;

  -- RLS'da o'chirish qoidasi yo'q (0 qator), jadval egasi uchun trigger to'sadi
  begin
    delete from tuzatishlar where id = v_t;
  exception when others then
    if sqlerrm not like '%o''chirilmaydi%' then raise; end if;
  end;
  if not exists (select 1 from tuzatishlar where id = v_t) then
    raise exception 'XATO: tuzatish o''chirildi!';
  end if;
  raise notice 'OK: tuzatish faqat o''z oyida, chegirma bilan, bekor qilinadi, o''chmaydi';
end $$;

reset role;

\echo '--- 0030: probniy davomati, VIP, arxiv, to''lov holati ---'
reset request.jwt.claim.sub;
insert into leads (id, ism, telefon, group_id, holat)
values ('bbbbbbbb-0000-0000-0000-000000000030', 'Probniy Sinov 0030', '+998901112233', 'NX', 'yangi');

set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana (NX)
do $$
begin
  perform probniy_belgila('NX', bugun_toshkent(), 'bbbbbbbb-0000-0000-0000-000000000030', 'keldi');
  if not exists (select 1 from jurnal_probniylar('NX', bugun_toshkent(), bugun_toshkent())
                 where belgilar ? bugun_toshkent()::text) then
    raise exception 'XATO: probniy belgisi jurnalda ko''rinmadi';
  end if;
  if exists (select 1 from jurnal_probniylar('N02', bugun_toshkent() - 30, bugun_toshkent())) then
    raise exception 'XATO: ustoz boshqa guruh probniylarini ko''rdi';
  end if;
  raise notice 'OK: ustoz probniyni o''z guruhida belgilaydi';
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare
  v_id text;
  v_e  uuid;
begin
  v_id := probniy_doimiy('bbbbbbbb-0000-0000-0000-000000000030');
  if not exists (select 1 from attendance a join lessons l on l.id = a.lesson_id
                 where a.student_id = v_id and l.group_id = 'NX' and l.sana = bugun_toshkent()) then
    raise exception 'XATO: probniy davomati o''quvchiga ko''chmadi';
  end if;
  raise notice 'OK: doimiy bo''lganda davomat tarixi saqlandi (%)', v_id;

  -- VIP: to'lamaydi, VIP olinsa narx qaytadi
  v_e := (select id from enrollments where student_id = 'S003' and group_id = 'NX');
  perform yozilish_hisoblari(v_e);
  perform vip_ozgartir(v_e, true, null);
  if exists (select 1 from invoices where enrollment_id = v_e and summa <> 0) then
    raise exception 'XATO: VIP oyda hisob 0 emas';
  end if;
  perform vip_ozgartir(v_e, false, null);
  if exists (select 1 from invoices where enrollment_id = v_e and summa <> 650000) then
    raise exception 'XATO: VIP olinganda narx qaytmadi';
  end if;
  raise notice 'OK: VIP — hisob 0, olinsa narx qaytadi';

  -- Arxiv: yozilishlar yopiladi, qarz qoladi, qaytariladi
  perform oquvchi_arxivla('S003', bugun_toshkent(), 'sinov uchun arxivga o''tkazildi', 'boshqa');
  if (select holat from students where id = 'S003') <> 'ketgan'
     or exists (select 1 from enrollments where student_id = 'S003' and holat <> 'tugagan') then
    raise exception 'XATO: arxivlash yozilishlarni yopmadi';
  end if;
  if not exists (select 1 from v_arxiv_oquvchilar where student_id = 'S003') then
    raise exception 'XATO: arxiv ro''yxatida yo''q';
  end if;
  perform oquvchi_arxivdan('S003');
  if (select holat from students where id = 'S003') <> 'faol' then
    raise exception 'XATO: arxivdan qaytmadi';
  end if;
  raise notice 'OK: arxivga o''tkazish va qaytarish';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  perform vip_ozgartir((select id from enrollments where student_id = 'S003' limit 1), true, null);
  raise exception 'XATO: ustoz VIP belgiladi!';
exception when others then
  if sqlerrm not like '%admin yoki direktor%' then raise; end if;
  raise notice 'OK: VIP faqat admin/direktorga';
end $$;

-- ============================================================
--  DAVOMAT QULFI (0031): ustoz o'tgan kunni REST orqali ham o'zgartira olmaydi
-- ============================================================
reset role;
reset request.jwt.claim.sub;
insert into lessons (group_id, sana, otkazildi) values ('N01', bugun_toshkent() - 2, true)
  on conflict (group_id, sana) do nothing;
insert into attendance (lesson_id, student_id, holat)
  select id, 'S001', 'keldi' from lessons where group_id = 'N01' and sana = bugun_toshkent() - 2
  on conflict do nothing;

set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana (N01)
\echo '--- 0031: ustoz o''tgan kun belgisini to''g''ridan o''zgartira olmaydi ---'
do $$
declare n int;
begin
  update attendance set holat = 'kelmadi'
   where student_id = 'S001'
     and lesson_id = (select id from lessons where group_id = 'N01' and sana = bugun_toshkent() - 2);
  get diagnostics n = row_count;
  if n > 0 then raise exception 'XATO: ustoz o''tgan kun davomatini REST orqali o''zgartirdi!'; end if;
  raise notice 'OK: o''tgan kun belgisi ustozga yopiq (0 qator)';

  begin
    insert into lessons (group_id, sana, otkazildi) values ('N01', bugun_toshkent() - 3, true);
    raise exception 'XATO: ustoz o''tgan kunga dars ochdi!';
  exception when insufficient_privilege then
    raise notice 'OK: o''tgan kunga dars ochish ustozga yopiq';
  end;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare n int;
begin
  update attendance set holat = 'kelmadi'
   where student_id = 'S001'
     and lesson_id = (select id from lessons where group_id = 'N01' and sana = bugun_toshkent() - 2);
  get diagnostics n = row_count;
  if n = 0 then raise exception 'XATO: admin o''tgan kunni tuzata olmadi'; end if;
  raise notice 'OK: admin o''tgan kunni tuzatdi';
end $$;

-- ============================================================
--  O'QUVCHI PROFILI QULFI (0032)
-- ============================================================
reset role;
reset request.jwt.claim.sub;
\echo '--- 0032: o''quvchi ismi/loginini o''zi o''zgartira olmaydi, admin o''zgartiradi ---'
do $$
declare v_id uuid;
begin
  select id into v_id from profiles where rol = 'oquvchi' limit 1;
  if v_id is null then raise notice 'SKIP: o''quvchi profili yo''q'; return; end if;
  perform set_config('request.jwt.claim.sub', v_id::text, true);
  begin
    update profiles set ism = 'Boshqa ism' where id = v_id;
    raise exception 'XATO: o''quvchi ismini o''zgartirdi!';
  exception when others then
    if sqlerrm not like '%adminiga murojaat%' then raise; end if;
    raise notice 'OK: o''quvchi ismi qulflangan';
  end;
  perform set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);
  update profiles set ism = 'Admin tuzatdi' where id = v_id;
  if (select ism from profiles where id = v_id) <> 'Admin tuzatdi' then
    raise exception 'XATO: admin o''quvchi ismini o''zgartira olmadi';
  end if;
  raise notice 'OK: admin o''quvchi profilini o''zgartira oladi';
end $$;

-- ============================================================
--  XARAJATLAR (0033): huquq, o'zgarmaslik, oylik moliya
-- ============================================================
reset role;
reset request.jwt.claim.sub;
set role authenticated;
\echo '--- 0033: xarajatlar ---'
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_id bigint; v jsonb;
begin
  insert into xarajatlar (toifa, summa, sana, izoh) values ('ijara', 3000000, bugun_toshkent(), 'sinov')
    returning id into v_id;
  v := oylik_moliya(to_char(bugun_toshkent(), 'YYYY-MM'));
  if (v ->> 'xarajat')::numeric < 3000000 then raise exception 'XATO: oylik_moliya xarajatni sanamadi: %', v; end if;
  if (v ->> 'foyda')::numeric <> (v ->> 'tushum')::numeric - (v ->> 'xarajat')::numeric then
    raise exception 'XATO: foyda noto''g''ri: %', v;
  end if;
  begin
    update xarajatlar set summa = 1 where id = v_id;
    raise exception 'XATO: xarajat summasi o''zgardi!';
  exception when others then
    if sqlerrm not like '%bekor qilib%' then raise; end if;
  end;
  update xarajatlar set bekor = true, bekor_sabab = 'sinov' where id = v_id;
  if (oylik_moliya(to_char(bugun_toshkent(), 'YYYY-MM')) ->> 'xarajat')::numeric >= (v ->> 'xarajat')::numeric then
    raise exception 'XATO: bekor xarajat hisobda qoldi';
  end if;
  raise notice 'OK: admin yozadi, summa o''zgarmaydi, bekor hisobdan chiqadi';
end $$;

set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
begin
  perform count(*) from xarajatlar;
  begin
    insert into xarajatlar (toifa, summa) values ('ofis', 1000);
    raise exception 'XATO: qabulxona xarajat yozdi!';
  exception when insufficient_privilege then
    raise notice 'OK: qabulxona faqat ko''radi';
  end;
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
declare n int;
begin
  select count(*) into n from xarajatlar;
  if n > 0 then raise exception 'XATO: ustoz xarajatlarni ko''rdi!'; end if;
  begin
    perform oylik_moliya(to_char(bugun_toshkent(), 'YYYY-MM'));
    raise exception 'XATO: ustoz moliyani ko''rdi!';
  exception when others then
    if sqlerrm not like '%faqat xodimlarga%' then raise; end if;
  end;
  raise notice 'OK: ustozga xarajat va moliya yopiq';
end $$;

reset role;
\echo ''
\echo '--- 0036: dam olish kunlari ---'
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  insert into dam_kunlar (sana, sabab) values (bugun_toshkent() + 1, 'ustozdan');
  raise exception 'XATO: ustoz dam kuni qo''shdi!';
exception when insufficient_privilege or others then
  if sqlerrm like 'XATO%' then raise; end if;
  raise notice 'OK: dam kunini faqat admin qo''shadi';
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
insert into dam_kunlar (sana, sabab) values (bugun_toshkent() - 2, 'Sinov bayrami');
do $$
begin
  if guruh_dars_kunimi('{1,2,3,4,5,6,7}', bugun_toshkent() - 2) then
    raise exception 'XATO: dam kuni dars kuni deb hisoblandi';
  end if;
  begin
    perform davomat_belgila('NX', bugun_toshkent() - 2, '{"S003":"keldi"}');
    if exists (select 1 from lessons where group_id = 'NX' and sana = bugun_toshkent() - 2) then
      -- shu kuni avvaldan dars ochilgan bo'lsa ruxsat — yangisi ochilmasligi kerak
      null;
    end if;
  exception when others then
    if sqlerrm not like '%dars kuni emas%' then raise; end if;
  end;
  if exists (select 1 from jsonb_array_elements(tushum_hisobot(bugun_toshkent() - 2, bugun_toshkent() - 2) -> 'qilinmagan')) then
    raise exception 'XATO: dam kuni "qilinmagan dars" bo''lib chiqdi';
  end if;
  raise notice 'OK: dam kuni — davomat so''ralmaydi, qilinmagan dars yo''q';
end $$;
reset role;

\echo '--- 0037/0038: woblar chegarasi, kunlik hisobot bir marta ---'
reset role;
-- 0064: "bir darsda eng ko'pi" va ±10 yo'q — ustozni OYLIK limit cheklaydi
-- 0086: guruh limiti tugasa — jami (barcha guruhlar) limitidan ketadi
create temp table limit_t (guruh int, jami int);
grant all on limit_t to authenticated;
insert into limit_t
select (select (x ->> 'qoldi')::int from jsonb_array_elements(l -> 'guruhlar') x where x ->> 'group_id' = 'NX'),
       (l -> 'jami' ->> 'qoldi')::int
from ustoz_woblar_limiti((select teacher_id from groups where id = 'NX'), to_char(bugun_toshkent(), 'YYYY-MM')) l;
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana (NX)
do $$
declare
  v_g int := (select guruh from limit_t);
  v_j int := (select jami from limit_t);
  v_nx jsonb;
begin
  if v_g <= 1 then raise exception 'XATO: test uchun NX limitida joy yo''q (%).', v_g; end if;
  -- Bir martada 10 dan ko'p — endi mumkin (limit ichida)
  perform woblar_ber('NX', 'S002', v_g);
  if (ustoz_woblar_limiti() -> 'guruhlar' -> 0 ->> 'qoldi')::int is null then
    raise exception 'XATO: ustoz_woblar_limiti guruhlarni qaytarmadi';
  end if;
  -- Guruh limiti tugadi — jamidan olinadi, guruh qoldig'i 0 da qoladi
  if v_j > v_g then
    perform woblar_ber('NX', 'S002', v_j - v_g);
    select x into v_nx from jsonb_array_elements(ustoz_woblar_limiti() -> 'guruhlar') x where x ->> 'group_id' = 'NX';
    if (v_nx ->> 'qoldi')::int <> 0 or (v_nx ->> 'jamidan')::int <> v_j - v_g then
      raise exception 'XATO: guruh qoldi/jamidan noto''g''ri: %', v_nx;
    end if;
    raise notice 'OK: 0086 — guruh limiti tugadi, % woblar jamidan', v_j - v_g;
  else
    raise notice 'DIQQAT: Diana''da boshqa guruh limiti yo''q — jamidan olish sinalmadi';
  end if;
  begin
    perform woblar_ber('NX', 'S002', 1);
    raise exception 'XATO: oylik limitdan oshdi!';
  exception when others then
    if sqlerrm not like '%Oylik limit%' then raise; end if;
  end;
  -- Minus limitga qaytadi
  perform woblar_ber('NX', 'S002', -2);
  perform woblar_ber('NX', 'S002', 2);
  begin
    insert into woblr (student_id, teacher_id, bergan_profile, ball, sabab, group_id)
    values ('S002', 'U01', '33333333-3333-3333-3333-333333333333', 1, 'faollik', 'NX');
    raise exception 'XATO: Woblar bo''limidan limitdan oshib berildi';
  exception when others then
    if sqlerrm not like '%Oylik limit%' then raise; end if;
  end;
  raise notice 'OK: 0064 — oylik limit, ±10 yo''q, minus qaytadi';
end $$;
reset role;
-- Admin limitsiz
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$ begin perform woblar_ber('NX', 'S002', 50); raise notice 'OK: 0064 — admin limitsiz'; end $$;
reset role;

do $$
begin
  if not kunlik_band('2026-10-01') then raise exception 'XATO: birinchi chaqiruv band qilolmadi'; end if;
  if kunlik_band('2026-10-01') then raise exception 'XATO: ikkinchi chaqiruv ham band qildi — hisobot ikki marta ketadi'; end if;
  if not kunlik_band('2026-10-02') then raise exception 'XATO: ertasi kuni band qilinmadi'; end if;
  raise notice 'OK: kunlik hisobot kuniga bir marta';
end $$;

\echo '--- 0040: Woblar market ---'
reset role;
insert into woblr_rewards (id, nom, narx_ball, qolgan_soni, cheksiz, holat) values
  ('cccccccc-0000-0000-0000-000000000001', 'Daftar',      2, 2, false, 'faol'),
  ('cccccccc-0000-0000-0000-000000000002', 'Qimmat sovga', 100000, 5, false, 'faol'),
  ('cccccccc-0000-0000-0000-000000000003', 'Stiker',      1, 0, true,  'faol'),
  ('cccccccc-0000-0000-0000-000000000004', 'Yopiq',       1, 9, false, 'yopilgan');
create temp table market_t (kalit text primary key, qiymat text);
grant all on market_t to authenticated;
insert into market_t values ('b0', woblar_balansi('S001')::text);

set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare
  v_kod text;
  v_b0  int := (select qiymat::int from market_t where kalit = 'b0');
begin
  if v_b0 < 5 then raise exception 'XATO: test uchun S001 da kamida 5 woblar bo''lishi kerak (%).', v_b0; end if;

  v_kod := market_buyurtma('cccccccc-0000-0000-0000-000000000001', 1);
  if v_kod !~ '^WM-[2-9A-HJ-NP-Z]{6}$' then raise exception 'XATO: kod shakli noto''g''ri: %', v_kod; end if;
  if (select balans from v_woblr_balance where student_id = 'S001') <> v_b0 - 2 then
    raise exception 'XATO: buyurtmadan keyin balans kamaymadi';
  end if;
  if (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000001') <> 1 then
    raise exception 'XATO: ombor kamaymadi';
  end if;
  insert into market_t values ('kod1', v_kod);

  begin
    perform market_buyurtma('cccccccc-0000-0000-0000-000000000001', 2);
    raise exception 'XATO: omborda yo''q narsa sotildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform market_buyurtma('cccccccc-0000-0000-0000-000000000002', 1);
    raise exception 'XATO: woblar yetmasa ham sotildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform market_buyurtma('cccccccc-0000-0000-0000-000000000004', 1);
    raise exception 'XATO: yopilgan mahsulot sotildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform market_buyurtma('cccccccc-0000-0000-0000-000000000003', 0);
    raise exception 'XATO: 0 dona buyurtma o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  -- To'g'ridan-to'g'ri yozish yopiq: faqat funksiyalar orqali
  begin
    insert into woblr_redemptions (student_id, reward_id, ball, kod, holat)
    values ('S001', 'cccccccc-0000-0000-0000-000000000003', 0, 'WM-TEST22', 'kutilmoqda');
    raise exception 'XATO: o''quvchi buyurtmani to''g''ridan-to''g''ri yozdi (0 woblar)';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  update woblr_redemptions set holat = 'berildi' where kod = v_kod;
  if (select holat from woblr_redemptions where kod = v_kod) <> 'kutilmoqda' then
    raise exception 'XATO: o''quvchi o''zi "berildi" qilib qo''ydi';
  end if;
  begin
    perform market_berildi(v_kod);
    raise exception 'XATO: o''quvchi market_berildi chaqira oldi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    insert into woblr_rewards (nom, narx_ball) values ('Bepul', 0);
    raise exception 'XATO: o''quvchi mahsulot qo''shdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  -- 0156: o'quvchi o'zi bekor qila olmaydi; admin bekor qiladi — woblar va ombor qaytadi
  begin
    perform market_bekor(v_kod, null);
    raise exception 'XATO: 0156 — o''quvchi buyurtmani o''zi bekor qildi (woblar qaytdi)';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);   -- admin
  perform market_bekor(v_kod, null);
  if (select balans from v_woblr_balance where student_id = 'S001') <> v_b0 then
    raise exception 'XATO: bekor qilinganda woblar qaytmadi';
  end if;
  if (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000001') <> 2 then
    raise exception 'XATO: bekor qilinganda ombor qaytmadi';
  end if;
  begin
    perform market_bekor(v_kod, null);
    raise exception 'XATO: bekor qilingan buyurtma qayta bekor bo''ldi (woblar ikki marta qaytadi)';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', '44444444-4444-4444-4444-444444444444', true);   -- yana o'quvchi

  -- Cheksiz: ombor sanalmaydi
  perform market_buyurtma('cccccccc-0000-0000-0000-000000000003', 3);
  if (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000003') <> 0 then
    raise exception 'XATO: cheksiz mahsulot ombori o''zgardi';
  end if;

  update market_t set qiymat = market_buyurtma('cccccccc-0000-0000-0000-000000000001', 1) where kalit = 'kod1';
  raise notice 'OK: market — sotib olish, chegaralar, bekor qilish';

  begin
    perform market_ombor_belgila('cccccccc-0000-0000-0000-000000000001', 50);
    raise exception 'XATO: o''quvchi omborni belgiladi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
end $$;

-- 0155: admin JAMI sonni beradi — olib ketilmagan buyurtma band bo'lib qoladi
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  -- Daftar: jami 2, bittasi S001 ga band (kod1, olib ketilmagan)
  if market_ombor_belgila('cccccccc-0000-0000-0000-000000000001', 2) <> 1
     or (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000001') <> 1 then
    raise exception 'XATO: 0155 — band buyurtma ombordan ayirilmadi (ikkinchi o''quvchiga ham sotiladi)';
  end if;
  begin
    perform market_ombor_belgila('cccccccc-0000-0000-0000-000000000001', 0);
    raise exception 'XATO: 0155 — jami band buyurtmalardan kam qilib qo''yildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if market_ombor_belgila('cccccccc-0000-0000-0000-000000000003', 7) <> 0 then
    raise exception 'XATO: 0155 — cheksiz mahsulotga son yozildi';
  end if;
  raise notice 'OK: 0155 — ombor band buyurtmalarni hisobga oladi';
end $$;
reset role;
set role authenticated;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  perform market_berildi((select qiymat from market_t where kalit = 'kod1'));
  raise exception 'XATO: ustoz buyurtmani berildi qildi';
exception when others then if sqlerrm like 'XATO%' then raise; end if;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_kod text := (select qiymat from market_t where kalit = 'kod1');
begin
  perform market_berildi(v_kod);
  if (select holat from woblr_redemptions where kod = v_kod) <> 'berildi' then
    raise exception 'XATO: admin berildi qilolmadi';
  end if;
  begin
    perform market_berildi(v_kod);
    raise exception 'XATO: bitta chek ikki marta berildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: market — admin beradi, chek bir marta';
end $$;

set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi
do $$
begin
  perform market_bekor((select qiymat from market_t where kalit = 'kod1'), null);
  raise exception 'XATO: berilgan narsani o''quvchi bekor qilib woblarni qaytardi';
exception when others then if sqlerrm like 'XATO%' then raise; end if;
end $$;

-- 0061: berilganini qabulxona emas, faqat admin bekor qiladi; reyting = balans
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
begin
  perform market_bekor((select qiymat from market_t where kalit = 'kod1'), null);
  raise exception 'XATO: qabulxona berilgan buyurtmani bekor qildi';
exception when others then if sqlerrm like 'XATO%' then raise; end if;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare
  v_kod text := (select qiymat from market_t where kalit = 'kod1');
  v_b0  int  := (select balans from v_woblr_balance where student_id = 'S001');
  v_q0  int  := (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000001');
begin
  if (select ball from woblr_leaderboard() where student_id = 'S001') <> v_b0 then
    raise exception 'XATO: reyting balansdan farq qiladi (Market sarfi ayrilmagan)';
  end if;
  perform market_bekor(v_kod, 'xato berildi');
  if (select balans from v_woblr_balance where student_id = 'S001') <> v_b0 + 2 then
    raise exception 'XATO: berilgan buyurtma bekor qilinganda woblar qaytmadi';
  end if;
  if (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000001') <> v_q0 + 1 then
    raise exception 'XATO: berilgan buyurtma bekor qilinganda ombor qaytmadi';
  end if;
  if (select ball from woblr_leaderboard() where student_id = 'S001') <> v_b0 + 2 then
    raise exception 'XATO: bekordan keyin reyting yangilanmadi';
  end if;
  raise notice 'OK: 0061 — admin berilganni bekor qiladi, reyting = balans';
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '--- 0042: oldindan buyurtma ---'
reset role;
insert into woblr_rewards (id, nom, narx_ball, qolgan_soni, cheksiz, holat, rejim) values
  ('cccccccc-0000-0000-0000-000000000005', 'Bozor futbolkasi', 1, 5, false, 'faol', 'oldindan');
-- S001 ga yana woblar (oldingi bloklar sarflagan)
insert into woblr (student_id, lesson_id, teacher_id, bergan_profile, ball, sabab)
select 'S001', l.id, 'U01', '33333333-3333-3333-3333-333333333333', 5, 'faollik'
from lessons l where l.group_id = 'N01' order by l.sana desc limit 1;

set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare v_kod text; v_kod2 text;
begin
  v_kod := market_buyurtma('cccccccc-0000-0000-0000-000000000005', 1);
  if (select holat from woblr_redemptions where kod = v_kod) <> 'buyurtma' then
    raise exception 'XATO: oldindan tovar buyurtmasi "buyurtma" holatida emas';
  end if;
  begin
    perform market_keldi(v_kod);
    raise exception 'XATO: o''quvchi o''zi "keldi" qildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  v_kod2 := market_buyurtma('cccccccc-0000-0000-0000-000000000005', 1);
  begin
    perform market_bekor(v_kod2, null);
    raise exception 'XATO: 0156 — o''quvchi buyurtmani o''zi bekor qildi (woblar qaytdi)';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);   -- admin
  perform market_bekor(v_kod2, null);   -- kelmagan buyurtmani ham admin bekor qila oladi
  perform set_config('request.jwt.claim.sub', '44444444-4444-4444-4444-444444444444', true);   -- yana o'quvchi
  if (select qolgan_soni from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000005') <> 4 then
    raise exception 'XATO: oldindan buyurtma bekor bo''lganda joy qaytmadi';
  end if;
  update market_t set qiymat = v_kod where kalit = 'kod1';
  raise notice 'OK: oldindan buyurtma — o''quvchi qismi';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  perform * from market_mahsulot_keldi('cccccccc-0000-0000-0000-000000000005', true);
  raise exception 'XATO: ustoz mahsulotni "keldi" qildi';
exception when others then if sqlerrm like 'XATO%' then raise; end if;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_soni int; v_kod text := (select qiymat from market_t where kalit = 'kod1');
begin
  select count(*) into v_soni from market_mahsulot_keldi('cccccccc-0000-0000-0000-000000000005', true);
  if v_soni <> 1 then raise exception 'XATO: keldi qilinganda % ta buyurtma tayyor bo''ldi (1 kutilgan)', v_soni; end if;
  if (select holat from woblr_redemptions where kod = v_kod) <> 'kutilmoqda' then
    raise exception 'XATO: buyurtma tayyor bo''lmadi';
  end if;
  if (select rejim from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000005') <> 'sotuvda' then
    raise exception 'XATO: mahsulot sotuvga o''tmadi';
  end if;
  perform market_berildi(v_kod);
  raise notice 'OK: oldindan buyurtma — keldi, sotuvga o''tdi, berildi';
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '--- 0043: mahsulotni o''chirish ---'
reset role;
insert into woblr_rewards (id, nom, narx_ball, qolgan_soni, cheksiz, holat) values
  ('cccccccc-0000-0000-0000-000000000006', 'O''chiriladigan', 1, 5, false, 'faol');
insert into woblr (student_id, lesson_id, teacher_id, bergan_profile, ball, sabab)
select 'S001', l.id, 'U01', '33333333-3333-3333-3333-333333333333', 3, 'faollik'
from lessons l where l.group_id = 'N01' order by l.sana desc limit 1;

set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi
do $$
begin
  update market_t set qiymat = market_buyurtma('cccccccc-0000-0000-0000-000000000006', 1) where kalit = 'kod1';
  insert into market_t values ('kod3', market_buyurtma('cccccccc-0000-0000-0000-000000000006', 1));
  begin
    perform * from market_mahsulot_ochir('cccccccc-0000-0000-0000-000000000006');
    raise exception 'XATO: o''quvchi mahsulotni o''chirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare
  v_berilgan text := (select qiymat from market_t where kalit = 'kod1');
  v_ochiq    text := (select qiymat from market_t where kalit = 'kod3');
  v_b0 int; v_soni int;
begin
  perform market_berildi(v_berilgan);
  select balans into v_b0 from v_woblr_balance where student_id = 'S001';
  select count(*) into v_soni from market_mahsulot_ochir('cccccccc-0000-0000-0000-000000000006');
  if v_soni <> 1 then raise exception 'XATO: % ta buyurtma bekor bo''ldi (1 kutilgan)', v_soni; end if;
  if exists (select 1 from woblr_rewards where id = 'cccccccc-0000-0000-0000-000000000006') then
    raise exception 'XATO: mahsulot o''chmadi';
  end if;
  if (select balans from v_woblr_balance where student_id = 'S001') <> v_b0 + 1 then
    raise exception 'XATO: ochiq buyurtmaning wobli qaytmadi';
  end if;
  if (select holat from woblr_redemptions where kod = v_berilgan) <> 'berildi'
     or (select mahsulot_nomi from woblr_redemptions where kod = v_berilgan) <> 'O''chiriladigan' then
    raise exception 'XATO: berilgan buyurtma tarixi buzildi';
  end if;
  raise notice 'OK: mahsulot o''chirildi — ochiq buyurtma bekor, tarix saqlandi';
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '--- 0046: tanaffus — qaytish sanasi ---'
do $$
begin
  update students set holat = 'tanaffus', qaytish_sana = '2026-10-05', tanaffus_sabab = 'Kasallik' where id = 'S002';
  if (select qaytish_sana from students where id = 'S002') is distinct from '2026-10-05'::date then
    raise exception 'XATO: qaytish sanasi saqlanmadi';
  end if;
  update students set holat = 'faol' where id = 'S002';
  if (select qaytish_sana from students where id = 'S002') is not null
     or (select tanaffus_sabab from students where id = 'S002') is not null then
    raise exception 'XATO: faolga qaytganda tanaffus maydonlari tozalanmadi';
  end if;
  raise notice 'OK: tanaffus — qaytish sanasi saqlanadi, faolda tozalanadi';
end $$;

\echo '--- 0047: bildirishnomalar ---'
reset role;
insert into bildirishnomalar (id, turi, sarlavha, kimga, filtr, yaratdi) values
  (9001, 'eslatma',   'N01 o''quvchilariga', array['oquvchi'], '{"guruh":"N01"}', '11111111-1111-1111-1111-111111111111'),
  (9002, 'sorovnoma', 'Hammaga savol',       array['oquvchi','ustoz'], '{}',   '11111111-1111-1111-1111-111111111111'),
  (9003, 'elon',      'Faqat ustozlarga',    array['ustoz'], '{}',              '11111111-1111-1111-1111-111111111111');
insert into bildirishnomalar (id, turi, sarlavha, kimga, holat) values (9004, 'elon', 'Yopilgan', array['oquvchi'], 'yopilgan');
insert into bildirishnoma_savollar (id, bildirishnoma_id, matn) values (9201, 9002, 'Hammaga savol');
insert into bildirishnoma_variantlar (id, bildirishnoma_id, savol_id, matn, tartib) values (9101, 9002, 9201, 'Ha', 0), (9102, 9002, 9201, 'Yo''q', 1);

set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001 (N01)
do $$
declare v jsonb := mening_bildirishnomalarim();
begin
  if not (v @> '[{"id":9001}]' and v @> '[{"id":9002}]') then raise exception 'XATO: o''quvchi o''ziga tegishlisini ko''rmadi: %', v; end if;
  if v @> '[{"id":9003}]' then raise exception 'XATO: ustozlarniki o''quvchiga chiqdi'; end if;
  if v @> '[{"id":9004}]' then raise exception 'XATO: yopilgan bildirishnoma chiqdi'; end if;
  if (select count(*) from bildirishnomalar where id = 9003) <> 0 then raise exception 'XATO: RLS — o''quvchi begona bildirishnomani o''qidi'; end if;

  begin
    perform sorovnomaga_javob(9002, array[9101, 9102]::bigint[]);
    raise exception 'XATO: bitta tanlovli so''rovnomada 2 ta ovoz o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform sorovnomaga_javob(9002, array[999999]::bigint[]);
    raise exception 'XATO: begona variantga ovoz o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    insert into bildirishnoma_javoblar (bildirishnoma_id, variant_id, profile_id) values (9002, 9101, auth.uid());
    raise exception 'XATO: javob to''g''ridan-to''g''ri yozildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  perform sorovnomaga_javob(9002, array[9101]::bigint[]);
  perform sorovnomaga_javob(9002, array[9102]::bigint[]);   -- fikrini o'zgartirdi
  if (select count(*) from bildirishnoma_javoblar where bildirishnoma_id = 9002) <> 1 then
    raise exception 'XATO: ovoz almashtirilganda eski ovoz qoldi';
  end if;
  if (select ovoz from sorovnoma_natija(9002) where variant_id = 9102) <> 1 then raise exception 'XATO: natija noto''g''ri'; end if;

  perform bildirishnoma_belgila(9001, true);
  if (mening_bildirishnomalarim() -> 0 ->> 'id') is null then null; end if;
  if not (select yopildi_at is not null from bildirishnoma_holat where bildirishnoma_id = 9001 and profile_id = auth.uid()) then
    raise exception 'XATO: yopildi belgilanmadi';
  end if;
  raise notice 'OK: bildirishnoma — o''quvchi: ko''rinish, ovoz, yopish';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
declare v jsonb := mening_bildirishnomalarim();
begin
  if not (v @> '[{"id":9003}]' and v @> '[{"id":9002}]') then raise exception 'XATO: ustoz o''ziga tegishlisini ko''rmadi'; end if;
  if v @> '[{"id":9001}]' then raise exception 'XATO: o''quvchilarniki ustozga chiqdi'; end if;
  begin
    perform * from sorovnoma_natija(9002);
    raise exception 'XATO: ovoz bermagan natijani ko''rdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    insert into bildirishnomalar (turi, sarlavha, kimga) values ('elon', 'Ustoz e''loni', array['oquvchi']);
    raise exception 'XATO: ustoz bildirishnoma yaratdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: bildirishnoma — ustoz: faqat o''ziniki, yarata olmaydi';
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  if (select count(*) from bildirishnomalar where id between 9001 and 9004) <> 4 then raise exception 'XATO: admin hammasini ko''rmadi'; end if;
  if (select javob_bergan from bildirishnoma_statistika() where bildirishnoma_id = 9002) <> 1 then raise exception 'XATO: statistika noto''g''ri'; end if;
  raise notice 'OK: bildirishnoma — admin: hammasi va statistika';
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  OTA-ONA QARZI (0051): ota-ona farzandining qarzini o'quvchining o'zi bilan bir xil ko'radi
-- ============================================================
reset role;
reset request.jwt.claim.sub;
insert into auth.users (id, email) values ('88888888-8888-8888-8888-888888888888', 's001-ota@wba.uz')
  on conflict do nothing;
update profiles set rol = 'ota_ona', ism = 'Sinov Ota'
  where id = '88888888-8888-8888-8888-888888888888';
-- 0116: bog'lanish students.ota_ona_id da
update students set ota_ona_id = '88888888-8888-8888-8888-888888888888' where id = 'S001';
\echo '--- 0051: ota-ona qarzi = o''quvchi qarzi ---'
set role authenticated;
do $$
declare v_oquvchi numeric; v_ota numeric;
begin
  perform set_config('request.jwt.claim.sub', '44444444-4444-4444-4444-444444444444', true);
  select coalesce(sum(qarz), 0) into v_oquvchi from v_enrollment_balance where student_id = 'S001';
  perform set_config('request.jwt.claim.sub', '88888888-8888-8888-8888-888888888888', true);
  select coalesce(sum(qarz), 0) into v_ota from v_enrollment_balance where student_id = 'S001';
  if v_ota is distinct from v_oquvchi then
    raise exception 'XATO: ota-ona qarzi % , o''quvchiniki %', v_ota, v_oquvchi;
  end if;
  raise notice 'OK: ota-ona qarzni to''g''ri ko''radi (%)', v_ota;
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  0116: ota-onada bir nechta farzand, begona bola yopiq, biriktirish
-- ============================================================
\echo '--- 0116: ota-ona — bir nechta farzand ---'
select ota_ona_biriktir('88888888-8888-8888-8888-888888888888', 'S002');
set role authenticated;
do $$
declare v_soni int; v_begona int; v_kod text;
begin
  perform set_config('request.jwt.claim.sub', '88888888-8888-8888-8888-888888888888', true);
  select count(*) into v_soni from students;
  if v_soni <> 2 then raise exception 'XATO: ota-ona % ta o''quvchini ko''rdi (2 kutilgan)', v_soni; end if;
  select count(*) into v_begona from enrollments where student_id not in ('S001', 'S002');
  if v_begona <> 0 then raise exception 'XATO: ota-ona begona yozilishni ko''rdi'; end if;
  if not app_farzandmi('S002') or app_farzandmi('S003') then
    raise exception 'XATO: app_farzandmi noto''g''ri';
  end if;
  begin
    perform market_buyurtma_farzand('S003', gen_random_uuid(), 1);
    raise exception 'XATO: begona bola nomidan buyurtma o''tdi';
  exception when others then
    if sqlerrm not like '%farzandingiz emas%' then raise; end if;
  end;
  begin
    perform ota_ona_biriktir('88888888-8888-8888-8888-888888888888', 'S003');
    raise exception 'XATO: ota-ona o''zi biriktirdi';
  exception when others then
    if sqlerrm not like '%huquqingiz yo%' then raise; end if;
  end;
  raise notice 'OK: ota-ona ikki farzandni ko''radi, begonasi yopiq';
end $$;
reset role;
reset request.jwt.claim.sub;
do $$
begin
  begin
    update teachers set telegram_user = 'https://t.me/x' where id = (select min(id) from teachers);
    raise exception 'XATO: noto''g''ri telegram user saqlandi';
  exception when check_violation then null;
  end;
  update teachers set telegram_user = 'ustoz_wba' where id = (select min(id) from teachers);
  perform ota_ona_uzish('S002');
  if exists (select 1 from students where id = 'S002' and ota_ona_id is not null) then
    raise exception 'XATO: uzish ishlamadi';
  end if;
  raise notice 'OK: telegram user tekshiruvi, uzish';
end $$;

-- ============================================================
--  0117: sinov darsidagi farzand — biriktirish, ko'rish, o'quvchiga o'tish
-- ============================================================
\echo '--- 0117: ota-ona — sinov darsidagi farzand ---'
do $$
declare v_lid uuid; v_soni int; v_begona uuid;
begin
  insert into leads (ism, telefon, holat) values ('Sinov Farzand', '+998900000117', 'keldi') returning id into v_lid;
  insert into leads (ism, telefon, holat) values ('Begona Lid', '+998900000118', 'keldi') returning id into v_begona;
  perform ota_ona_lid_biriktir('88888888-8888-8888-8888-888888888888', v_lid);

  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claim.sub', '88888888-8888-8888-8888-888888888888', true);
  select count(*) into v_soni from ota_ona_lidlarim();
  if v_soni <> 1 then raise exception 'XATO: ota-ona % ta sinovdagi farzandni ko''rdi (1 kutilgan)', v_soni; end if;
  begin
    perform ota_ona_lid_kabinet(v_begona);
    raise exception 'XATO: begona lid kabineti ochildi';
  exception when others then
    if sqlerrm not like '%farzandingiz emas%' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('role', 'postgres', true);

  -- Lid o'quvchiga aylandi — ota-ona o'quvchiga o'tadi
  update students set ota_ona_id = null where id = 'S003';
  update leads set student_id = 'S003' where id = v_lid;
  if not exists (select 1 from students where id = 'S003' and ota_ona_id = '88888888-8888-8888-8888-888888888888') then
    raise exception 'XATO: lid o''quvchiga aylanganda ota-ona o''tmadi';
  end if;
  update students set ota_ona_id = null where id = 'S003';
  delete from leads where id in (v_lid, v_begona);
  begin
    perform ota_ona_uzish('S001');
    raise exception 'XATO: oxirgi farzand uzildi';
  exception when others then
    if sqlerrm not like '%oxirgi farzandi%' then raise; end if;
  end;
  raise notice 'OK: sinovdagi farzand — ko''rish, begona yopiq, o''quvchiga o''tish, oxirgi farzand uzilmaydi';
end $$;

\echo '--- 0117: farzand chiqib ketsa — ota-ona avtomatik o''chadi, qaytsa yoqiladi ---'
do $$
declare v_holat text; v_eski student_status;
begin
  -- 8888 ning yagona farzandi S001
  select holat into v_eski from students where id = 'S001';
  update students set holat = 'ketgan' where id = 'S001';
  select holat into v_holat from profiles where id = '88888888-8888-8888-8888-888888888888';
  if v_holat <> 'bloklangan' then raise exception 'XATO: farzand ketganda ota-ona % qoldi', v_holat; end if;
  update students set holat = v_eski where id = 'S001';
  select holat into v_holat from profiles where id = '88888888-8888-8888-8888-888888888888';
  if v_holat <> 'faol' then raise exception 'XATO: farzand qaytganda ota-ona yoqilmadi (%)', v_holat; end if;
  raise notice 'OK: ota-ona farzand bilan birga o''chadi va qaytadi';
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '--- 0052: bir nechta savolli so''rovnoma ---'
reset role;
insert into bildirishnomalar (id, turi, sarlavha, kimga) values (9005, 'sorovnoma', 'Ikki savolli', array['oquvchi']);
insert into bildirishnoma_savollar (id, bildirishnoma_id, matn, kop_tanlov, tartib) values
  (9211, 9005, 'Dars vaqti qulaymi?', false, 0),
  (9212, 9005, 'Qaysi fanlar qiziq?', true, 1);
insert into bildirishnoma_variantlar (id, bildirishnoma_id, savol_id, matn, tartib) values
  (9111, 9005, 9211, 'Ha', 0), (9112, 9005, 9211, 'Yo''q', 1),
  (9113, 9005, 9212, 'Ingliz', 0), (9114, 9005, 9212, 'Matematika', 1), (9115, 9005, 9212, 'Rus', 2);
do $$
begin
  begin
    insert into bildirishnoma_variantlar (bildirishnoma_id, savol_id, matn) values (9002, 9211, 'Begona');
    raise exception 'XATO: variant boshqa so''rovnoma savoliga bog''landi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: variant faqat o''z so''rovnomasi savoliga';
end $$;

set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare v jsonb := mening_bildirishnomalarim();
begin
  if jsonb_array_length((select x -> 'savollar' from jsonb_array_elements(v) x where (x ->> 'id')::int = 9005)) <> 2 then
    raise exception 'XATO: savollar ro''yxatda kelmadi';
  end if;
  begin
    perform sorovnomaga_javob(9005, array[9111]::bigint[]);
    raise exception 'XATO: 2-savolga javobsiz o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform sorovnomaga_javob(9005, array[9111, 9112, 9113]::bigint[]);
    raise exception 'XATO: bitta tanlovli savolga 2 ta javob o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform sorovnomaga_javob(9005, array[9112, 9113, 9114]::bigint[]);   -- 2-savol — bir nechta
  if (select count(*) from bildirishnoma_javoblar where bildirishnoma_id = 9005 and profile_id = auth.uid()) <> 3 then
    raise exception 'XATO: javoblar to''liq yozilmadi';
  end if;
  if (select count(distinct savol_id) from sorovnoma_natija(9005)) <> 2
     or (select ovoz from sorovnoma_natija(9005) where variant_id = 9114) <> 1 then
    raise exception 'XATO: natija savollar bo''yicha noto''g''ri';
  end if;
  raise notice 'OK: so''rovnoma — bir nechta savol, har biriga javob, natija';
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  0066/0075 — ustoz maoshi: stavka ÷ N × darslar, ketma-ket 3+ qoldirish,
--  zamena, ustoz o'zinikini ko'radi, direktor tasdig'i → xarajat
-- ============================================================
\echo '--- ustoz maoshi ---'
reset role;
reset request.jwt.claim.sub;
insert into teacher_salaries (teacher_id, qiymati) select id, 100000 from teachers on conflict (teacher_id) do nothing;
insert into teacher_salaries (teacher_id, qiymati) values ('U01', 220000)
  on conflict (teacher_id) do update set qiymati = excluded.qiymati;
insert into groups (id, nom, subject_id, teacher_id, boshlanish, tugash, kun_turi, oylik_narx) values
  ('NM1', 'Maosh test', 'ingliz-tili', 'U01', '12:00', '13:30', 'toq', 500000);
insert into students (id, fish, qoshilgan_sana) values
  ('SM1', 'Maosh Bir', '2026-08-01'), ('SM2', 'Maosh Ikki', '2026-08-01'),
  ('SM3', 'Maosh Uch', '2026-08-01'), ('SM4', 'Maosh Tort', '2026-08-01');
-- Avgustdagi birinchi 13 dars kuni
create temp table _mk as
  select row_number() over (order by k) as i, k::date as sana
  from generate_series('2026-08-01'::date, '2026-08-31', '1 day') k, groups g
  where g.id = 'NM1' and guruh_dars_kunimi(g.kunlar, k::date);
delete from _mk where i > 13;
insert into lessons (group_id, sana, otkazildi) select 'NM1', sana, true from _mk;
insert into enrollments (student_id, group_id, boshlandi) values
  ('SM1', 'NM1', '2026-08-01'), ('SM2', 'NM1', '2026-08-01'), ('SM4', 'NM1', '2026-08-01');
-- SM3 — 4-darsdan qo'shilgan
insert into enrollments (student_id, group_id, boshlandi) select 'SM3', 'NM1', sana from _mk where i = 4;
-- SM2: 4-5-6 ketma-ket kelmadi (ayiriladi); SM4: 2, 4, 7-8 (seriya < 3 — ayirilmaydi)
insert into attendance (lesson_id, student_id, holat)
  select l.id, s.id, case
    when s.id = 'SM2' and k.i in (4, 5, 6) then 'kelmadi'
    when s.id = 'SM4' and k.i in (2, 4, 7, 8) then 'kelmadi'
    else 'keldi' end::attendance_status
  from _mk k join lessons l on l.group_id = 'NM1' and l.sana = k.sana
  cross join (values ('SM1'), ('SM2'), ('SM3'), ('SM4')) s(id)
  where not (s.id = 'SM3' and k.i < 4);

do $$
declare r record;
begin
  for r in select * from maosh_qatorlari('2026-08') where group_id = 'NM1' loop
    if r.n <> 13 or r.summa <> (case r.student_id when 'SM1' then 220000 when 'SM4' then 220000 else 169231 end) then
      raise exception 'XATO: % — N %, % dars, summa % (kutilgan 220000/13×…)', r.student_id, r.n, r.hisob_darslar, r.summa;
    end if;
  end loop;
  if (select ayirildi from maosh_qatorlari('2026-08') where group_id = 'NM1' and student_id = 'SM2') <> 3 then
    raise exception 'XATO: ketma-ket 3 qoldirish ayirilmadi';
  end if;
  -- 13-dars zamena: o'sha dars ulushi (U01 stavkasi bilan) U02 ga
  update lessons set zamena_teacher_id = 'U02'
   where group_id = 'NM1' and sana = (select sana from _mk where i = 13);
  if (select sum(summa) from maosh_qatorlari('2026-08') where group_id = 'NM1' and teacher_id = 'U02') <> 4 * 16923
     or (select summa from maosh_qatorlari('2026-08') where group_id = 'NM1' and teacher_id = 'U01' and student_id = 'SM1') <> 203077 then
    raise exception 'XATO: zamena ulushi noto''g''ri';
  end if;
  raise notice 'OK: maosh — 220000÷13×10, ketma-ket 3 ayiriladi, 1–2 to''lanadi, oy o''rtasidan, zamena 1/13';
end $$;

-- Bugungi dars — zamena huquqi
insert into lessons (group_id, sana) values ('NM1', bugun_toshkent());
insert into enrollments (student_id, group_id, boshlandi) values ('SM1', 'NM1', bugun_toshkent())
  on conflict do nothing;

set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- Diana (U01) — guruh ustozi
do $$
begin
  perform zamena_belgila('NM1', bugun_toshkent(), 'U02', 'kasal');
  begin
    perform zamena_belgila('NM1', (select min(sana) from lessons where group_id = 'NM1'), 'U02', 'x');
    raise exception 'XATO: ustoz o''tgan darsga zamena qo''ydi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if (select count(*) from ustoz_maosh('2026-08')) <> 1 or (select teacher_id from ustoz_maosh('2026-08')) <> 'U01' then
    raise exception 'XATO: ustoz boshqalarning maoshini ko''rdi';
  end if;
  if jsonb_array_length(ustoz_maosh_tafsilot('2026-08', 'U01')) = 0 then
    raise exception 'XATO: ustoz o''z maoshi tafsilotini ko''rmadi';
  end if;
  begin
    perform ustoz_maosh_tafsilot('2026-08', 'U02');
    raise exception 'XATO: ustoz boshqa ustoz tafsilotini ko''rdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    insert into maosh_harakatlar (teacher_id, davr, turi, summa) values ('U01', '2026-08', 'bonus', 999);
    raise exception 'XATO: ustoz o''ziga bonus yozdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  -- 0146: zamena kuni guruh ustozi woblar bera olmaydi
  begin
    perform woblar_ber('NM1', 'SM1', 1);
    raise exception 'XATO: zamena kuni guruh ustozi woblar berdi';
  exception when others then
    if sqlerrm like 'XATO%' then raise; end if;
    if sqlerrm not like '%zamena%' then raise exception 'XATO: boshqa sabab bilan to''sildi: %', sqlerrm; end if;
  end;
  raise notice 'OK: maosh — ustoz faqat o''zinikini ko''radi; zamenani bugunga qo''ya oladi, o''tganga yo''q';
end $$;

set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';   -- Komila (U02) — o'rinbosar
do $$
begin
  if not app_teaches_group('NM1') or (select count(*) from groups where id = 'NM1') <> 1 then
    raise exception 'XATO: o''rinbosar zamena guruhini ko''rmadi';
  end if;
  -- 0146: o'rinbosar zamena kuni woblar bera oladi
  if woblar_ber('NM1', 'SM1', 1) < 1 then
    raise exception 'XATO: o''rinbosar zamena kuni woblar bera olmadi';
  end if;
  begin
    perform zamena_belgila('NM1', bugun_toshkent(), 'U03', 'x');
    raise exception 'XATO: o''rinbosar zamenani o''zgartirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    update lessons set zamena_teacher_id = 'U03' where group_id = 'NM1' and sana = bugun_toshkent();
    if (select zamena_teacher_id from lessons where group_id = 'NM1' and sana = bugun_toshkent()) = 'U03' then
      raise exception 'XATO: o''rinbosar to''g''ridan zamenani o''zgartirdi';
    end if;
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: zamena — o''rinbosar guruhni bugun ko''radi, zamenani o''zgartira olmaydi';
end $$;

set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
insert into maosh_harakatlar (teacher_id, davr, turi, summa, izoh) values
  ('U01', '2026-08', 'avans', 30000, 'test'),
  ('U01', '2026-08', 'bonus', 20000, 'test'),
  ('U01', '2026-08', 'jarima', 10000, 'test'),
  ('U01', '2026-08', 'tuzatish', -5000, 'test xato');
do $$
declare r record;
begin
  select * into r from ustoz_maosh('2026-08') where teacher_id = 'U01';
  if r.yakuniy <> r.hisob - 30000 + 20000 - 10000 - 5000 then
    raise exception 'XATO: yakuniy noto''g''ri: hisob %, yakuniy %', r.hisob, r.yakuniy;
  end if;
  begin
    perform maosh_tasdiqla('2026-08');
    raise exception 'XATO: admin maoshni tasdiqladi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: maosh — avans/bonus/jarima/tuzatish; tasdiq faqat direktorda';
end $$;

set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';   -- direktor
do $$
declare v_yak numeric; v_av numeric;
begin
  select yakuniy, avans into v_yak, v_av from ustoz_maosh('2026-08') where teacher_id = 'U01';
  perform maosh_tasdiqla('2026-08');
  -- 0112: tasdiq hisobni qulflaydi, xarajat to'lov bilan yoziladi
  if exists (select 1 from xarajatlar where izoh like 'Ustoz maoshi · 2026-08%') then
    raise exception 'XATO: tasdiq xarajat yozdi';
  end if;
  if not (select tasdiqlangan from ustoz_maosh('2026-08') where teacher_id = 'U01') then
    raise exception 'XATO: oy tasdiqlangan ko''rinmadi';
  end if;
  begin
    insert into maosh_harakatlar (teacher_id, davr, turi, summa) values ('U01', '2026-08', 'bonus', 1);
    raise exception 'XATO: qulflangan oyga bonus yozildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform maosh_qayta_och('2026-08', 'test');
  if maosh_oy_qulfmi('2026-08') then
    raise exception 'XATO: oy qayta ochilmadi';
  end if;
  raise notice 'OK: maosh — direktor tasdig''i, oy qulfi, qayta ochish';
end $$;

set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi
do $$
begin
  begin
    perform ustoz_maosh('2026-08');
    raise exception 'XATO: o''quvchi maoshni ko''rdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if (select count(*) from teacher_salaries) > 0 or (select count(*) from maosh_harakatlar) > 0 then
    raise exception 'XATO: o''quvchi stavka/harakatni ko''rdi';
  end if;
  raise notice 'OK: maosh — o''quvchiga yopiq';
end $$;
reset role;
reset request.jwt.claim.sub;
-- Keyingi testlarga NM1 xalaqit bermasin
update groups set holat = 'yopilgan' where id = 'NM1';

-- ============================================================
--  0067 — takroriy o'quvchilar va birlashtirish
-- ============================================================
\echo '--- takroriy o''quvchilar ---'
reset role;
reset request.jwt.claim.sub;
insert into students (id, fish, shaxsiy_tel, ota_tel, qoshilgan_sana) values
  ('S901', 'Asilya Muhammadeva',  '+998 90 111 22 33', '901112200', '2026-09-01'),
  ('S902', 'Muhummadeva Asilya',  '901112233',          null,        '2026-10-01'),
  ('S903', 'Bobur Karimov',       null,                 '901112200', '2026-09-01'),
  ('S904', 'Dilshod Karimov',     null,                 '901112200', '2026-09-01');
insert into enrollments (student_id, group_id, boshlandi) values ('S901', 'N01', '2026-09-01');
insert into enrollments (student_id, group_id, boshlandi) values ('S902', 'N02', '2026-10-01');
insert into payments (student_id, enrollment_id, sana, davr, summa, usul, qabul_qildi)
select 'S902', e.id, '2026-10-03', '2026-10', 100000, 'naqd', '22222222-2222-2222-2222-222222222222'
from enrollments e where e.student_id = 'S902';

set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare r jsonb;
begin
  if ism_kaliti('Muhummadeva  Asilya') <> ism_kaliti('asilya muhummadeva') then
    raise exception 'XATO: so''z tartibi farqi solishtirilmadi';
  end if;
  if not exists (select 1 from takroriy_oquvchilar() where a_id = 'S901' and b_id = 'S902') then
    raise exception 'XATO: imlo farqli juftlik topilmadi';
  end if;
  if exists (select 1 from takroriy_oquvchilar() where a_id = 'S903' and b_id = 'S904') then
    raise exception 'XATO: aka-uka (faqat ota telefoni bir xil) takror deb chiqdi';
  end if;

  r := oquvchi_birlashtir('S901', 'S902');
  if (r ->> 'qatnashuv')::int <> 1 or (r ->> 'tolov')::int <> 1 then
    raise exception 'XATO: yozuvlar ko''chmadi: %', r;
  end if;
  if (select count(*) from enrollments where student_id = 'S901') <> 2
     or exists (select 1 from payments where student_id = 'S902') then
    raise exception 'XATO: qatnashuv/to''lov asosiyga o''tmadi';
  end if;
  if (select holat from students where id = 'S902') <> 'ketgan'
     or (select arxiv_sabab from students where id = 'S902') <> 'Birlashtirildi → S901' then
    raise exception 'XATO: ikkinchisi arxivga tushmadi';
  end if;
  if exists (select 1 from takroriy_oquvchilar() where b_id = 'S902' or a_id = 'S902') then
    raise exception 'XATO: birlashtirilgan juftlik qayta chiqdi';
  end if;
  if not exists (select 1 from audit_log where amal = 'BIRLASHTIRISH' and obyekt_id = 'S901') then
    raise exception 'XATO: birlashtirish auditga tushmadi';
  end if;

  -- Bitta guruhda ikkalasi faol — to'xtashi kerak
  begin
    perform oquvchi_birlashtir('S901', 'S001');
    raise exception 'XATO: bitta guruhdagilar birlashdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  if (select holat from students where id = 'S001') = 'ketgan' then
    raise exception 'XATO: to''xtatilgan birlashtirishdan keyin S001 arxivlandi';
  end if;
  insert into oquvchi_takror_emas (a, b) values ('S903', 'S904');
  raise notice 'OK: takroriy — imlo/so''z tartibi, aka-uka chiqmaydi, birlashtirish, arxiv, audit';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  begin
    perform takroriy_oquvchilar();
    raise exception 'XATO: ustoz takroriylar ro''yxatini ko''rdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform oquvchi_birlashtir('S903', 'S904');
    raise exception 'XATO: ustoz o''quvchilarni birlashtirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: takroriy — ustozga yopiq';
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  0068 — boshqa xodimlar (faqat admin)
-- ============================================================
\echo '--- boshqa xodimlar ---'
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
insert into boshqa_xodimlar (ism, lavozim, oylik) values ('Test Farrosh', 'Farrosh', 2000000);
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
begin
  if (select count(*) from boshqa_xodimlar) > 0 then
    raise exception 'XATO: qabulxona boshqa xodimlarni (oyligini) ko''rdi';
  end if;
  raise notice 'OK: boshqa xodimlar — faqat admin';
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '=== TEST TUGADI ==='

\echo '--- 0062: davomat hisoboti — kutilgan belgilar ---'
reset role;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare r jsonb := hisobot_davomat('2020-01-01', bugun_toshkent());
        b jsonb := r->'belgilar'; d jsonb := r->'darslar';
begin
  if (b->>'kutilgan')::int <> (b->>'keldi')::int
                              + (b->>'kelmadi')::int + (b->>'belgilanmagan')::int then
    raise exception 'XATO: kutilgan belgi qismlar yig''indisiga teng emas: %', b;
  end if;
  if (d->>'reja')::int <> (d->>'otildi')::int + (d->>'belgilanmagan')::int then
    raise exception 'XATO: darslar reja <> o''tildi + belgilanmagan: %', d;
  end if;
  if (b->>'kutilgan')::int < (select sum((g->>'kutilgan')::int) from jsonb_array_elements(r->'guruhlar') g) then
    raise exception 'XATO: guruhlar yig''indisi jamidan katta';
  end if;
  raise notice 'OK: 0062 — darslar %, belgilar %', d, b;
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '--- 0063: an''anaviy bozordan xarid ---'
reset role;
insert into woblr (student_id, lesson_id, teacher_id, bergan_profile, ball, sabab)
select 'S001', l.id, 'U01', '33333333-3333-3333-3333-333333333333', 7, 'faollik'
from lessons l where l.group_id = 'N01' order by l.sana desc limit 1;
set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare v_b0 int := (select balans from v_woblr_balance where student_id = 'S001'); v_kod text;
begin
  v_kod := market_bozor_xarid('  Shokolad   katta ', 3);
  if (select balans from v_woblr_balance where student_id = 'S001') <> v_b0 - 3 then raise exception 'XATO: bozor xaridida woblar yechilmadi'; end if;
  if (select tur || '|' || holat || '|' || mahsulot_nomi || '|' || coalesce(reward_id::text, 'null')
        from woblr_redemptions where kod = v_kod) <> 'bozor|kutilmoqda|Shokolad katta|null' then
    raise exception 'XATO: bozor xaridi noto''g''ri yozildi';
  end if;
  begin perform market_bozor_xarid('Velosiped', v_b0 + 100); raise exception 'XATO: woblar yetmasa ham o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin perform market_bozor_xarid(' ', 1); raise exception 'XATO: nomsiz xarid o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin perform market_bozor_xarid('Ruchka', 0); raise exception 'XATO: 0 woblar o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin
    perform market_bekor(v_kod, null);
    raise exception 'XATO: 0156 — o''quvchi buyurtmani o''zi bekor qildi (woblar qaytdi)';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);   -- admin
  perform market_bekor(v_kod, null);
  perform set_config('request.jwt.claim.sub', '44444444-4444-4444-4444-444444444444', true);   -- yana o'quvchi
  if (select balans from v_woblr_balance where student_id = 'S001') <> v_b0 then raise exception 'XATO: bozor xaridi bekor qilinganda woblar qaytmadi'; end if;
  raise notice 'OK: 0063 — bozor xaridi, chegaralar, bekor';
end $$;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  perform market_bozor_xarid('Ruchka', 1);
  raise exception 'XATO: admin o''quvchi nomidan bozor xaridi qildi';
exception when others then if sqlerrm like 'XATO%' then raise; end if;
end $$;
reset role;
reset request.jwt.claim.sub;

\echo '--- 0065: market takliflari ---'
set role authenticated;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare v_id uuid;
begin
  insert into woblr_takliflar (student_id, nom, havola, qachon) values ('S001', 'Futbol to''pi', 'https://uzum.uz/x', 'keyingi_bozor')
  returning id into v_id;
  begin
    insert into woblr_takliflar (student_id, nom) values ('S002', 'Begona nomidan');
    raise exception 'XATO: o''quvchi boshqa bola nomidan taklif yubordi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin
    insert into woblr_takliflar (student_id, nom, holat) values ('S001', 'O''zi tasdiqladi', 'olib_kelindi');
    raise exception 'XATO: o''quvchi taklifni o''zi "olib kelindi" qildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin
    insert into woblr_takliflar (student_id, nom, havola) values ('S001', 'Yomon havola', 'javascript:alert(1)');
    raise exception 'XATO: http bo''lmagan havola o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  update woblr_takliflar set holat = 'olib_kelindi' where id = v_id;
  if (select holat from woblr_takliflar where id = v_id) <> 'yangi' then
    raise exception 'XATO: o''quvchi taklif holatini o''zgartirdi';
  end if;
  raise notice 'OK: 0065 — o''quvchi taklif yuboradi, holatni o''zgartira olmaydi';
end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  if exists (select 1 from woblr_takliflar) then raise exception 'XATO: ustoz o''quvchi takliflarini ko''rdi'; end if;
end $$;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona (xodim)
do $$
declare v_id uuid := (select id from woblr_takliflar where nom = 'Futbol to''pi');
begin
  update woblr_takliflar set holat = 'korib_chiqamiz', admin_javob = 'Bozorga olib kelamiz' where id = v_id;
  if (select holat from woblr_takliflar where id = v_id) <> 'korib_chiqamiz' then
    raise exception 'XATO: xodim taklif holatini o''zgartira olmadi';
  end if;
  begin
    update woblr_takliflar set nom = 'Boshqa narsa' where id = v_id;
    raise exception 'XATO: xodim taklif mazmunini o''zgartirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  raise notice 'OK: 0065 — xodim holat va javobni o''zgartiradi, mazmun o''zgarmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  0076/0077 — manager: rol, nazorat, ogohlantirish, jarima, admin maoshi
-- ============================================================
\echo '--- manager ---'
reset role;
reset request.jwt.claim.sub;
insert into auth.users (id, email) values ('abcdef00-0000-4000-8000-000000000077', 'manager@wba.uz');
update profiles set ism = 'Menejer' where id = 'abcdef00-0000-4000-8000-000000000077';

set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  begin
    update profiles set rol = 'manager' where id = 'abcdef00-0000-4000-8000-000000000077';
    raise exception 'XATO: admin manager rolini berdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    insert into maosh_harakatlar (profile_id, davr, turi, summa) values ('22222222-2222-2222-2222-222222222222', '2026-10', 'jarima', 1000);
    raise exception 'XATO: admin xodimga jarima yozdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform ogohlantir(null, 'U01', null, 'test');
    raise exception 'XATO: admin ogohlantirish berdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: manager — admin manager bera olmaydi, xodimga jarima va ogohlantirish yo''q';
end $$;

set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';   -- direktor
update profiles set rol = 'manager' where id = 'abcdef00-0000-4000-8000-000000000077';

set request.jwt.claim.sub = 'abcdef00-0000-4000-8000-000000000077';   -- manager
do $$
begin
  if not app_is_admin() or not app_is_staff() or not app_is_manager() or app_is_direktor() then
    raise exception 'XATO: manager huquqlari noto''g''ri';
  end if;
  perform nazorat_yig();
  perform ogohlantir(null, 'U01', null, 'Kechikdingiz');
  perform ogohlantir(null, 'U01', null, 'Davomat qilinmadi');
  begin
    perform nazorat_jarima('U01', null, 50000, 'test');
    raise exception 'XATO: 2 ta ogohlantirishda jarima o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if ogohlantir(null, 'U01', null, 'Woblar berilmadi') <> 3 then
    raise exception 'XATO: ogohlantirish soni 3 emas';
  end if;
  perform nazorat_jarima('U01', null, 50000, '3 ogohlantirish');
  insert into xodim_oylik (profile_id, summa) values ('22222222-2222-2222-2222-222222222222', 3000000);
  insert into maosh_harakatlar (profile_id, davr, turi, summa, izoh)
    values ('22222222-2222-2222-2222-222222222222', to_char(bugun_toshkent(), 'YYYY-MM'), 'jarima', 100000, 'kech');
  if (select yakuniy from xodim_maosh(to_char(bugun_toshkent(), 'YYYY-MM'))
      where profile_id = '22222222-2222-2222-2222-222222222222') <> 2900000 then
    raise exception 'XATO: xodim maoshi noto''g''ri';
  end if;
  raise notice 'OK: manager — nazorat, 3 ogohlantirish → jarima, xodim oyligi';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- Diana (U01)
do $$
begin
  if (select count(*) from ogohlantirishlar) <> 3 then
    raise exception 'XATO: ustoz o''z ogohlantirishlarini ko''rmadi';
  end if;
  if (select count(*) from nazorat_hodisalar) > 0 or (select count(*) from xodim_oylik) > 0 then
    raise exception 'XATO: ustoz nazorat yoki xodim oyligini ko''rdi';
  end if;
  if not exists (select 1 from maosh_harakatlar where teacher_id = 'U01' and izoh like 'Nazorat:%') then
    raise exception 'XATO: nazorat jarimasi ustoz maoshiga tushmadi';
  end if;
  raise notice 'OK: manager — ustoz o''z ogohlantirish va jarimasini ko''radi, nazorat yopiq';
end $$;

set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
begin
  if (select count(*) from xodim_oylik) <> 1 or (select count(*) from xodim_maosh(to_char(bugun_toshkent(), 'YYYY-MM'))) <> 1 then
    raise exception 'XATO: xodim faqat o''z oyligini ko''rishi kerak';
  end if;
  raise notice 'OK: manager — xodim faqat o''z oyligini ko''radi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0078 — nazorat xabarlari direktorga faqat yoqsa
set role authenticated;
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';   -- direktor
do $$
begin
  if bildirishnoma_menga(array['xodim'], '{"rol":"manager"}') then
    raise exception 'XATO: o''chiq turganda direktorga nazorat xabari chiqdi';
  end if;
  perform nazorat_direktorga_ozgartir(true);
  if not bildirishnoma_menga(array['xodim'], '{"rol":"manager"}') then
    raise exception 'XATO: yoqilganda direktorga nazorat xabari chiqmadi';
  end if;
  perform nazorat_direktorga_ozgartir(false);
  raise notice 'OK: 0078 — direktorga nazorat xabari faqat yoqsa';
end $$;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  begin
    perform nazorat_direktorga_ozgartir(true);
    raise exception 'XATO: admin direktor sozlamasini o''zgartirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if bildirishnoma_menga(array['xodim'], '{"rol":"manager"}') then
    raise exception 'XATO: adminga nazorat xabari chiqdi';
  end if;
  raise notice 'OK: 0078 — admin o''zgartira olmaydi, unga chiqmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  0079 — darsni boshqa kunga ko'chirish
-- ============================================================
\echo '--- dars ko''chirish ---'
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- Diana — N01 ustozi
do $$
declare
  v_eski  date := (select min(k::date) from generate_series(bugun_toshkent() + 1, bugun_toshkent() + 14, '1 day') k, groups g
                   where g.id = 'N01' and guruh_dars_kunimi(g.kunlar, k::date)
                     and not exists (select 1 from lessons l where l.group_id = 'N01' and l.sana = k::date));
  v_yangi date := (select min(k::date) from generate_series(bugun_toshkent() + 1, bugun_toshkent() + 14, '1 day') k, groups g
                   where g.id = 'N01' and not guruh_dars_kuni('N01', k::date)
                     and not exists (select 1 from dam_kunlar d where d.sana = k::date)
                     and not exists (select 1 from lessons l where l.group_id = 'N01' and l.sana = k::date));
begin
  perform dars_kochir('N01', v_eski, v_yangi, 'test');
  if guruh_dars_kuni('N01', v_eski) or not guruh_dars_kuni('N01', v_yangi) then
    raise exception 'XATO: ko''chirishdan keyin dars kunlari noto''g''ri';
  end if;
  begin
    perform davomat_belgila('N01', v_eski, '{}'::jsonb);
    raise exception 'XATO: ko''chirilgan kunga davomat qo''yildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform dars_kochir('N01', bugun_toshkent() - 7, v_yangi + 1, 'x');
    raise exception 'XATO: ustoz o''tgan darsni ko''chirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform dars_kochir('N01', v_eski, null);
  if not guruh_dars_kuni('N01', v_eski) or guruh_dars_kuni('N01', v_yangi) then
    raise exception 'XATO: bekor qilingach dars kunlari tiklanmadi';
  end if;
  raise notice 'OK: 0079 — dars ko''chirildi, eski kun yopiq, bekor qilish tiklaydi';
end $$;
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';   -- Komila — boshqa ustoz
do $$
begin
  begin
    perform dars_kochir('N01', bugun_toshkent() + 1, bugun_toshkent() + 2, 'x');
    raise exception 'XATO: begona ustoz darsni ko''chirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0079 — begona ustoz ko''chira olmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;
do $$
declare v_eski date; v_yangi date;
begin
  select min(k::date) into v_eski from generate_series(bugun_toshkent() + 1, bugun_toshkent() + 14, '1 day') k, groups g
   where g.id = 'N01' and guruh_dars_kunimi(g.kunlar, k::date) and not exists (select 1 from lessons l where l.group_id = 'N01' and l.sana = k::date);
  select min(k::date) into v_yangi from generate_series(bugun_toshkent() + 1, bugun_toshkent() + 14, '1 day') k
   where not guruh_dars_kuni('N01', k::date) and not exists (select 1 from dam_kunlar d where d.sana = k::date)
     and not exists (select 1 from lessons l where l.group_id = 'N01' and l.sana = k::date);
  perform dars_kochir('N01', v_eski, v_yangi, 'test');
  begin
    update lessons set otkazildi = true where group_id = 'N01' and sana = v_eski;
    raise exception 'XATO: ko''chirilgan kunga dars o''tildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform dars_kochir('N01', v_eski, null);
  raise notice 'OK: 0079 — ko''chirilgan kun qulfi (trigger)';
end $$;

-- 0081 — oyda 12 dars: dam olish guruhi chiqmaydi, taklif bo'sh kunga
do $$
declare v_davr text := to_char(bugun_toshkent(), 'YYYY-MM');
begin
  perform dars_kam_tekshir();
  if exists (select 1 from dars_kam_eslatma e join groups g on g.id = e.group_id where g.kun_turi = 'dam_olish') then
    raise exception 'XATO: dam olish guruhiga 12 dars eslatmasi chiqdi';
  end if;
  if exists (select 1 from groups g, kochirish_takliflari(g.id, v_davr) t
             where t.taklif is not null and (guruh_dars_kuni(g.id, t.taklif)
                    or exists (select 1 from dam_kunlar d where d.sana = t.taklif))) then
    raise exception 'XATO: taklif guruhning dars kuniga yoki dam kuniga tushdi';
  end if;
  raise notice 'OK: 0081 — 12 dars eslatmasi va ko''chirish taklifi';
end $$;

-- 0082 — kelgusi zamenalarim: o'rinbosar oldindan ko'radi, begona ko'rmaydi
reset role;
insert into lessons (group_id, sana, zamena_teacher_id) values ('N01', bugun_toshkent() + 20, 'U02')
  on conflict (group_id, sana) do update set zamena_teacher_id = 'U02';
set role authenticated;
set request.jwt.claim.sub = '55555555-5555-5555-5555-555555555555';   -- Komila (U02)
do $$
begin
  if not exists (select 1 from mening_zamenalarim() where group_id = 'N01' and sana = bugun_toshkent() + 20) then
    raise exception 'XATO: o''rinbosar kelgusi zamenasini ko''rmadi';
  end if;
  if app_teaches_group('N01') and not app_zamena_bugun('N01') and (select teacher_id from groups where id = 'N01') <> 'U02' then
    raise exception 'XATO: kelgusi zamena guruhni oldindan ochib qo''ydi';
  end if;
  raise notice 'OK: 0082 — kelgusi zamena ro''yxatda, guruh oldindan ochilmaydi';
end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- Diana
do $$
begin
  if exists (select 1 from mening_zamenalarim() where sana = bugun_toshkent() + 20) then
    raise exception 'XATO: begona ustoz zamenani ko''rdi';
  end if;
end $$;
reset role;
reset request.jwt.claim.sub;

-- ============================================================
--  0083 — ketish sabablari
-- ============================================================
\echo '--- ketish sabablari ---'
reset role;
insert into students (id, fish, qoshilgan_sana) values ('SK1', 'Ketish Test', bugun_toshkent() - 60) on conflict do nothing;
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
declare v jsonb;
begin
  begin
    perform oquvchi_arxivla('SK1', bugun_toshkent(), null, 'boshqa');
    raise exception 'XATO: "Boshqa" izohsiz o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    perform oquvchi_arxivla('SK1', bugun_toshkent(), 'ko''chdi', 'kochdi');
    raise exception 'XATO: 0138 — qisqa izoh o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  perform oquvchi_arxivla('SK1', bugun_toshkent(), 'Chilonzor tumaniga ko''chib ketishdi', 'kochdi');
  if (select ketish_sababi from students where id = 'SK1') <> 'kochdi' then
    raise exception 'XATO: ketish sababi yozilmadi';
  end if;
  v := ketish_tahlili(bugun_toshkent() - 1, bugun_toshkent());
  if not exists (select 1 from jsonb_array_elements(v -> 'sabablar') x where x ->> 'sabab' = 'kochdi') then
    raise exception 'XATO: tahlilda sabab yo''q: %', v;
  end if;
  perform ketish_sababi_belgila('SK1', 'narx', null);
  perform oquvchi_arxivdan('SK1');
  if (select ketish_sababi from students where id = 'SK1') is not null then
    raise exception 'XATO: arxivdan qaytganda sabab qoldi';
  end if;
  raise notice 'OK: 0083 — sabab majburiy, tahlil, o''zgartirish, qaytarishda tozalanadi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0084 — muzlatish bayrog'i (faqat admin), hisobot funksiyalari
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  begin
    perform sheets_muzlat(true);
    raise exception 'XATO: ustoz Sheets''ni muzlatdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0084 — muzlatishni ustoz qila olmaydi';
end $$;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  perform sheets_muzlat(true);
  if not sheets_muzlatilganmi() then raise exception 'XATO: muzlatilmadi'; end if;
  perform sheets_muzlat(false);
  if sheets_muzlatilganmi() then raise exception 'XATO: qaytarilmadi'; end if;
  raise notice 'OK: 0084 — admin muzlatadi va qaytaradi';
end $$;
reset role;
reset request.jwt.claim.sub;
do $$
declare k jsonb := kunlik_qoshimcha(bugun_toshkent()); m jsonb := ertangi_maslahat(bugun_toshkent());
begin
  if k ->> 'rasmiy' is null or m -> 'qarzdorlar' is null then
    raise exception 'XATO: hisobot funksiyalari bo''sh: % %', k, m;
  end if;
  raise notice 'OK: 0084 — kunlik_qoshimcha va ertangi_maslahat ishlaydi';
end $$;

-- 0104 — oylik test: ustoz kiritadi, admin e'lon qiladi, foiz bazada
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz Diana (N01)
do $$
declare t uuid; t2 uuid; f numeric;
begin
  insert into oylik_testlar (group_id, davr, turi, maks) values ('N01', '2026-10', 'ball', 40) returning id into t;
  insert into oylik_test_natijalar (test_id, student_id, ball) values (t, 'S001', 34);
  insert into oylik_test_natijalar (test_id, student_id, keldi, ball) values (t, 'S002', false, 20);
  select foiz into f from oylik_test_natijalar where test_id = t and student_id = 'S001';
  if f <> 85.0 then raise exception 'XATO: 34/40 foizi %', f; end if;
  if (select foiz from oylik_test_natijalar where test_id = t and student_id = 'S002') is not null then
    raise exception 'XATO: kelmaganga foiz yozildi';
  end if;
  begin
    insert into oylik_test_natijalar (test_id, student_id, ball) values (t, 'S003', 41);
    raise exception 'XATO: maksdan oshgan ball o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    update oylik_test_natijalar set elon_qilingan = true where test_id = t and student_id = 'S001';
    raise exception 'XATO: ustoz e''lon qildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    insert into oylik_testlar (group_id, davr, turi) values ('N02', '2026-10', 'foiz');
    raise exception 'XATO: ustoz begona guruhga test ochdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  insert into oylik_testlar (group_id, davr, turi, bolimlar)
    values ('N01', '2026-09', 'bolimlar', '[{"nom":"Reading","maks":40},{"nom":"Listening","maks":40}]') returning id into t2;
  insert into oylik_test_natijalar (test_id, student_id, bolim_ballar) values (t2, 'S001', '{30,35}');
  -- (30/40 = 75% + 35/40 = 87.5%) / 2 = 81.25
  if (select foiz from oylik_test_natijalar where test_id = t2) <> 81.3 then
    raise exception 'XATO: bo''limlar foizi %', (select foiz from oylik_test_natijalar where test_id = t2);
  end if;
  raise notice 'OK: 0104 — ustoz kiritadi, foiz hisoblanadi, e''lon/begona guruh/maksdan oshish to''siladi';
end $$;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
begin
  if exists (select 1 from oylik_test_natijalar) or exists (select 1 from oylik_natijalarim()) then
    raise exception 'XATO: e''lon qilinmagan natija o''quvchiga ko''rindi';
  end if;
  raise notice 'OK: 0104 — e''lon qilinmagan natija o''quvchiga yopiq';
end $$;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  update oylik_test_natijalar n set elon_qilingan = true
    from oylik_testlar t where t.id = n.test_id and t.davr = '2026-10' and n.student_id = 'S001';
  if (select elon_vaqti from oylik_test_natijalar n join oylik_testlar t on t.id = n.test_id
       where t.davr = '2026-10' and n.student_id = 'S001') is null then
    raise exception 'XATO: e''lon vaqti yozilmadi';
  end if;
  raise notice 'OK: 0104 — admin bitta o''quvchini e''lon qiladi';
end $$;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
declare r record;
begin
  select * into r from oylik_natijalarim();
  if r.foiz <> 85.0 or r.orin <> 1 or r.davr <> '2026-10' then
    raise exception 'XATO: o''quvchi natijasi noto''g''ri: %', r;
  end if;
  if (select count(*) from oylik_test_natijalar) <> 1 then
    raise exception 'XATO: o''quvchi boshqa natijani ko''rdi';
  end if;
  raise notice 'OK: 0104 — o''quvchi e''lon qilingan natijasi va o''rnini ko''radi';
end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  update oylik_test_natijalar set ball = 10 where student_id = 'S001'
    and test_id = (select id from oylik_testlar where group_id = 'N01' and davr = '2026-10');
  if (select ball from oylik_test_natijalar n join oylik_testlar t on t.id = n.test_id
       where t.davr = '2026-10' and n.student_id = 'S001') <> 34 then
    raise exception 'XATO: ustoz e''lon qilingan natijani o''zgartirdi';
  end if;
  begin
    update oylik_testlar set maks = 50 where group_id = 'N01' and davr = '2026-10';
    raise exception 'XATO: e''lon qilingan testning maksi o''zgardi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0104 — e''lon qilingan natija va test ustozdan qulflangan';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0104 — IELTS: Overall band IELTS qoidasi bilan yaxlitlanadi
do $$
declare t uuid;
begin
  insert into oylik_testlar (group_id, davr, turi) values ('N02', '2026-08', 'ielts') returning id into t;
  insert into oylik_test_natijalar (test_id, student_id, bolim_ballar) values (t, 'S003', '{7,6.5,6,7.5}');
  if (select ball from oylik_test_natijalar where test_id = t) <> 7.0 then
    raise exception 'XATO: IELTS overall % (7.0 kerak)', (select ball from oylik_test_natijalar where test_id = t);
  end if;
  update oylik_test_natijalar set bolim_ballar = '{6,6,6,6.5}' where test_id = t;     -- 6.125 → 6.0
  if (select ball from oylik_test_natijalar where test_id = t) <> 6.0 then raise exception 'XATO: 6.125 → 6.0 bo''lmadi'; end if;
  update oylik_test_natijalar set bolim_ballar = '{6,6.5,6,6.5}' where test_id = t;   -- 6.25 → 6.5
  if (select ball from oylik_test_natijalar where test_id = t) <> 6.5 then raise exception 'XATO: 6.25 → 6.5 bo''lmadi'; end if;
  begin
    update oylik_test_natijalar set bolim_ballar = '{6.3,6,6,6}' where test_id = t;
    raise exception 'XATO: 6.3 band o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0104 — IELTS overall yaxlitlash (6.75→7, 6.125→6, 6.25→6.5), 0.5 qadam';
end $$;

-- 0104 — bo'limlar har xil shkalada: Grammar 70/100, Writing 7/9, Speaking 3/9
do $$
declare t uuid;
begin
  insert into oylik_testlar (group_id, davr, turi, bolimlar)
    values ('N02', '2026-07', 'bolimlar', '[{"nom":"Grammar","maks":100},{"nom":"Writing","maks":9},{"nom":"Speaking","maks":9}]') returning id into t;
  insert into oylik_test_natijalar (test_id, student_id, bolim_ballar) values (t, 'S003', '{70,7,3}');
  -- (70 + 77.78 + 33.33) / 3 = 60.4
  if (select foiz from oylik_test_natijalar where test_id = t) <> 60.4 then
    raise exception 'XATO: aralash shkala foizi %', (select foiz from oylik_test_natijalar where test_id = t);
  end if;
  update oylik_test_natijalar set bolim_ballar = '{70,null,null}' where test_id = t;   -- faqat Grammar
  if (select foiz from oylik_test_natijalar where test_id = t) <> 70.0 then raise exception 'XATO: yozilmagan bo''lim hisobga kirdi'; end if;
  raise notice 'OK: 0104 — bo''limlar har biri o''z shkalasida, foiz = o''rtacha, bo''sh bo''lim hisobga kirmaydi';
end $$;

-- 0104 — e'londa o'quvchi/ota-onaga eslatma, qaytarganda yopiladi, manzil bir marta
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_id uuid; v_b bigint; m jsonb;
begin
  select n.id into v_id from oylik_test_natijalar n join oylik_testlar t on t.id = n.test_id
   where t.davr = '2026-10' and n.student_id = 'S001';
  select bildirishnoma_id into v_b from oylik_test_xabar where natija_id = v_id;
  if v_b is null then raise exception 'XATO: e''londa eslatma yozilmadi'; end if;
  if (select matn from bildirishnomalar where id = v_b) not like 'Oktabr 2026 · %34 / 40 (85%' then
    raise exception 'XATO: eslatma matni: %', (select matn from bildirishnomalar where id = v_b);
  end if;
  m := oylik_xabar_manzil(v_id);
  if m is null or m ->> 'student' <> 'S001' then raise exception 'XATO: manzil: %', m; end if;
  if oylik_xabar_manzil(v_id) is not null then raise exception 'XATO: tashqi xabar ikki marta'; end if;
  update oylik_test_natijalar set elon_qilingan = false where id = v_id;
  if (select holat from bildirishnomalar where id = v_b) <> 'yopilgan' then raise exception 'XATO: qaytarganda eslatma yopilmadi'; end if;
  update oylik_test_natijalar set elon_qilingan = true where id = v_id;
  if (select holat from bildirishnomalar where id = v_b) <> 'faol' then raise exception 'XATO: qayta e''londa eslatma ochilmadi'; end if;
  raise notice 'OK: 0104 — e''lon eslatmasi, push/Telegram manzili bir marta, qaytarish/qayta e''lon';
end $$;
set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi S001
do $$
begin
  if not exists (select 1 from jsonb_array_elements(mening_bildirishnomalarim()) b where b ->> 'sarlavha' = 'Oylik test natijasi chiqdi') then
    raise exception 'XATO: o''quvchiga eslatma ko''rinmadi';
  end if;
  begin
    perform oylik_xabar_manzil((select id from oylik_test_natijalar limit 1));
    raise exception 'XATO: o''quvchi manzil oldi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0104 — o''quvchi eslatmani ko''radi, manzilni ololmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0105 — tasdiqlanmagan to'lov hodisasi direktorga yoziladi
reset role;
reset request.jwt.claim.sub;
do $$
declare v_dir uuid; v_pid bigint;
begin
  select id into v_dir from profiles where rol = 'direktor' and holat = 'faol' order by created_at limit 1;
  if v_dir is null then
    insert into auth.users (id, email) values ('66666666-6666-6666-6666-666666666666', 'direktor0105@wba.uz');
    update profiles set rol = 'direktor', ism = 'Farrux' where id = '66666666-6666-6666-6666-666666666666';
    v_dir := '66666666-6666-6666-6666-666666666666';
  end if;
  insert into nazorat_hodisalar (turi, sana, profile_id, tafsilot, kalit)
  values ('tolov_tasdiqlanmadi', bugun_toshkent(), '22222222-2222-2222-2222-222222222222', 'sinov 0105', 'tast:sinov0105');
  if (select profile_id from nazorat_hodisalar where kalit = 'tast:sinov0105') <> v_dir then
    raise exception 'XATO: tasdiqlanmagan to''lov hodisasi direktorga yozilmadi';
  end if;
  insert into nazorat_hodisalar (turi, sana, profile_id, tafsilot, kalit)
  values ('tolov_kech', bugun_toshkent(), '22222222-2222-2222-2222-222222222222', 'sinov 0105', 'kech:sinov0105');
  if (select profile_id from nazorat_hodisalar where kalit = 'kech:sinov0105') <> '22222222-2222-2222-2222-222222222222' then
    raise exception 'XATO: kech kiritilgan to''lov mas''uli o''zgarib ketdi';
  end if;
  raise notice 'OK: 0105 — tasdiqlanmagan to''lov direktorga, kech kiritilgan — kiritganga';
end $$;

-- 0106 — ism va familiya alohida, to'liq nom trigger bilan
reset role;
reset request.jwt.claim.sub;
do $$
declare v_gr text;
begin
  insert into students (id, fish) values ('SI1', 'Lid Nomi');
  if (select ismi from students where id = 'SI1') <> 'Lid Nomi' or (select familiya from students where id = 'SI1') is not null then
    raise exception 'XATO: faqat to''liq nomdan ismi yozilmadi';
  end if;
  update students set ismi = ' Ali ', familiya = ' Valiyev ' where id = 'SI1';
  if (select fish from students where id = 'SI1') <> 'Ali Valiyev' then raise exception 'XATO: fish yig''ilmadi'; end if;
  update students set familiya = '' where id = 'SI1';
  if (select fish from students where id = 'SI1') <> 'Ali' or (select familiya from students where id = 'SI1') is not null then
    raise exception 'XATO: familiyasiz nom';
  end if;
  update students set fish = 'Eski Skript' where id = 'SI1';
  if (select ismi from students where id = 'SI1') <> 'Eski Skript' then raise exception 'XATO: fish ismi ga tushmadi'; end if;
  begin
    update students set ismi = '  ', familiya = 'Valiyev' where id = 'SI1';
    raise exception 'XATO: ismsiz o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  update students set ismi = 'Amirxan', familiya = 'Anvarbekov' where id = 'S001';
  if (select ism from profiles where id = '44444444-4444-4444-4444-444444444444') <> 'Amirxan Anvarbekov' then
    raise exception 'XATO: o''quvchi profili yangilanmadi';
  end if;

  insert into teachers (id, ism) values ('UI1', 'Bozorov Ali');
  insert into groups (id, nom, teacher_id, boshlanish, tugash, kun_turi, oylik_narx)
    values ('GI1', 'Fan · Bozorov Ali · 08:00-09:00', 'UI1', '08:00', '09:00', 'toq', 100000);
  update teachers set ismi = 'Ali', familiya = 'Bozorov' where id = 'UI1';
  if (select ism from teachers where id = 'UI1') <> 'Ali Bozorov' then raise exception 'XATO: ustoz nomi yig''ilmadi'; end if;
  select nom into v_gr from groups where id = 'GI1';
  if v_gr <> 'Fan · Ali Bozorov · 08:00-09:00' then raise exception 'XATO: guruh nomi: %', v_gr; end if;
  raise notice 'OK: 0106 — ism/familiya, to''liq nom, profil va guruh nomi';
end $$;

-- 0107 — boshqa guruhga o'tgan probniy: eski belgi yangi jurnalga o'tmaydi
reset role;
reset request.jwt.claim.sub;
do $$
declare v_lid uuid; v_dars uuid; v_sana date := bugun_toshkent();
begin
  insert into leads (ism, telefon, holat, sinov_sana, group_id)
  values ('Sinov Bola', '+998900000999', 'qongiroq', v_sana, 'N01') returning id into v_lid;
  insert into lessons (group_id, sana) values ('N01', v_sana)
    on conflict do nothing;
  select id into v_dars from lessons where group_id = 'N01' and sana = v_sana limit 1;
  insert into probniy_davomat (lesson_id, lead_id, holat) values (v_dars, v_lid, 'keldi');
  if not exists (select 1 from jurnal_probniylar('N01', v_sana, v_sana) j where j.lead_id = v_lid and j.belgilar ? v_sana::text) then
    raise exception 'XATO: eski guruh jurnalida belgi yo''q';
  end if;
  update leads set group_id = 'N02' where id = v_lid;
  if exists (select 1 from jurnal_probniylar('N01', v_sana, v_sana) j where j.lead_id = v_lid) then
    raise exception 'XATO: bola eski guruh jurnalida qoldi';
  end if;
  if not exists (select 1 from jurnal_probniylar('N02', v_sana, v_sana) j where j.lead_id = v_lid and j.belgilar = '{}'::jsonb) then
    raise exception 'XATO: yangi guruh jurnali noto''g''ri';
  end if;
  if not exists (select 1 from probniy_davomat where lead_id = v_lid) then raise exception 'XATO: belgi o''chib ketdi'; end if;
  raise notice 'OK: 0107 — probniy boshqa guruhga o''tdi, belgi saqlangan, yangi jurnalga o''tmagan';
end $$;

-- 0108 — sozlanadigan ro'yxatlar
reset role;
reset request.jwt.claim.sub;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
begin
  insert into royxatlar (tur, kalit, nom, tartib) values ('lid_manba', 'k_facebook', 'Facebook', 50);
  insert into leads (ism, telefon, manba, holat) values ('Royxat Sinov', '+998900000997', 'k_facebook', 'yangi');
  begin
    insert into leads (ism, telefon, manba, holat) values ('Royxat Xato', '+998900000996', 'yoq_variant', 'yangi');
    raise exception 'XATO: ro''yxatda yo''q manba o''tdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  update royxatlar set faol = false where tur = 'lid_manba' and kalit = 'k_facebook';
  -- eski yozuv o'zgartirilsa ham ishlaydi, yashirilganni yangidan tanlab bo'lmaydi
  update leads set izoh = 'tahrir' where telefon = '+998900000997';
  begin
    insert into leads (ism, telefon, manba, holat) values ('Royxat Xato', '+998900000996', 'k_facebook', 'yangi');
    raise exception 'XATO: yashirilgan variant tanlandi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  begin
    update royxatlar set faol = false where tur = 'xarajat_toifa' and kalit = 'maosh';
    raise exception 'XATO: tizim varianti yashirildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  update royxatlar set nom = 'Oylik maosh' where tur = 'xarajat_toifa' and kalit = 'maosh';
  update royxatlar set nom = 'Maosh' where tur = 'xarajat_toifa' and kalit = 'maosh';
  raise notice 'OK: 0108 — admin variant qo''shadi, tekshiruv, yashirish, tizim varianti himoyasi';
end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  if not exists (select 1 from royxatlar where tur = 'woblar_sabab') then raise exception 'XATO: ustoz ro''yxatni o''qiy olmadi'; end if;
  begin
    insert into royxatlar (tur, kalit, nom) values ('lid_manba', 'k_ustoz', 'Ustozdan');
    raise exception 'XATO: ustoz variant qo''shdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0108 — ustoz o''qiydi, o''zgartira olmaydi';
end $$;

-- 0109 — bir nechta guruh va xato o'quvchini o'chirish
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  begin
    perform oquvchi_xato_ochir('S002', 'xato');
    raise exception 'XATO: ustoz o''quvchini o''chirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0109 — ustoz o''chira olmaydi';
end $$;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$
declare
  g1 text; g2 text; v_id text; v_keyingi text; n int;
begin
  select id into g1 from groups order by id limit 1;
  select id into g2 from groups where id <> g1 order by id limit 1;

  v_id := oquvchi_qosh(jsonb_build_object('fish', 'Xato Kiritilgan', 'group_id', g1,
    'chegirma_summa', '50000', 'chegirma_oy', '1',
    'qoshimcha_guruhlar', jsonb_build_array(jsonb_build_object('group_id', g2, 'boshlandi', ''))));

  select count(*) into n from enrollments where student_id = v_id;
  if n <> 2 then raise exception 'XATO: 2 guruh kutilgan, % ta', n; end if;
  if (select chegirma_summa from enrollments where student_id = v_id and group_id = g2) <> 0 then
    raise exception 'XATO: chegirma ikkinchi guruhga ham yozildi';
  end if;
  if (select chegirma_summa from enrollments where student_id = v_id and group_id = g1) <> 50000 then
    raise exception 'XATO: chegirma birinchi guruhga yozilmadi';
  end if;

  -- Bir guruh ikki marta: hech narsa yaratilmaydi
  select count(*) into n from students;
  begin
    perform oquvchi_qosh(jsonb_build_object('fish', 'Ikki Marta', 'group_id', g1,
      'qoshimcha_guruhlar', jsonb_build_array(jsonb_build_object('group_id', g1))));
    raise exception 'XATO: bir guruhga ikki marta yozildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if (select count(*) from students) <> n then raise exception 'XATO: yarim o''quvchi qoldi'; end if;

  -- Davomati bor o'quvchi o'chmaydi
  begin
    perform oquvchi_xato_ochir((select student_id from attendance limit 1), 'xato');
    raise exception 'XATO: davomati bor o''quvchi o''chdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  -- Sababsiz o'chmaydi
  begin
    perform oquvchi_xato_ochir(v_id, '  ');
    raise exception 'XATO: sababsiz o''chdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;

  perform oquvchi_xato_ochir(v_id, 'Ikki marta kiritilgan');
  if exists (select 1 from students where id = v_id) then raise exception 'XATO: o''chmadi'; end if;
  if exists (select 1 from enrollments where student_id = v_id) then raise exception 'XATO: yozilishlar qoldi'; end if;
  if (select jsonb_array_length(nusxa -> 'yozilishlar') from oquvchi_ochirilgan where student_id = v_id) <> 2 then
    raise exception 'XATO: jurnalda nusxa to''liq emas';
  end if;

  v_keyingi := keyingi_id('students', 'S', 3);
  if v_keyingi <= v_id then raise exception 'XATO: ID qayta berildi: %', v_keyingi; end if;
  raise notice 'OK: 0109 — 2 guruh, chegirma 1-guruhga, to''siq, jurnal, ID qayta berilmaydi';
end $$;

-- 0110 — dars kunlari tarixi
do $$
declare
  v_bugun date := bugun_toshkent();
  v_dan date := (date_trunc('month', bugun_toshkent() - 10) + interval '5 day')::date;
  v_keyin date := bugun_toshkent() + 7;
  v_soni int;
begin
  insert into groups (id, nom, boshlanish, tugash, oylik_narx, kunlar)
  values ('GJ1', 'Jadval sinovi', '10:00', '11:30', 100000, '{1,3,5}'), ('GJ2', 'Blok sinovi', '10:00', '11:30', 100000, '{1,2,3,4,5,6,7}');
  if (select count(*) from guruh_jadvali where group_id = 'GJ1') <> 1 then raise exception 'XATO: yangi guruh tarixi yo''q'; end if;

  -- Kelgusi sanadan: bugungi jadval o'zgarmaydi
  if not guruh_jadval_ozgartir('GJ1', '{2,4,6}', v_keyin) then raise exception 'XATO: o''zgarish yozilmadi'; end if;
  if guruh_kunlari('GJ1', v_bugun) <> '{1,3,5}' then raise exception 'XATO: bugungi jadval o''zgardi'; end if;
  if guruh_kunlari('GJ1', v_keyin) <> '{2,4,6}' then raise exception 'XATO: yangi jadval kuchga kirmadi'; end if;
  if (select kunlar from groups where id = 'GJ1') <> '{1,3,5}' then raise exception 'XATO: groups.kunlar erta o''zgardi'; end if;

  -- O'sha oyda belgilanmagan dars bo'lsa, saqlanmaydi
  perform guruhga_biriktir('S003', 'GJ2', date_trunc('month', v_dan)::date, '{}'::jsonb);
  if cardinality(guruh_belgilanmagan_kunlar('GJ2', v_dan)) = 0 then raise exception 'XATO: belgilanmagan kun topilmadi'; end if;
  begin
    perform guruh_jadval_ozgartir('GJ2', '{1,3,5}', v_dan);
    raise exception 'XATO: belgilanmagan dars bilan saqlandi';
  exception when others then
    if sqlerrm like 'XATO%' then raise; end if;
    if sqlerrm not like 'Dars kunlari o''zgarmadi%' then raise exception 'XATO: boshqa xabar: %', sqlerrm; end if;
  end;
  if (select count(*) from guruh_jadvali where group_id = 'GJ2') <> 1 then raise exception 'XATO: bloklanganda tarix o''zgardi'; end if;

  -- Hamma dars belgilansa, saqlanadi; eski kunlar eski jadvalda qoladi
  insert into lessons (group_id, sana, otkazildi)
  select 'GJ2', d, true from unnest(guruh_belgilanmagan_kunlar('GJ2', v_dan)) d
  on conflict (group_id, sana) do update set otkazildi = true;
  if not guruh_jadval_ozgartir('GJ2', '{1,3,5}', v_dan) then raise exception 'XATO: belgilangach saqlanmadi'; end if;
  if guruh_kunlari('GJ2', v_dan - 1) <> '{1,2,3,4,5,6,7}' then raise exception 'XATO: o''tgan kun jadvali o''zgardi'; end if;
  if (select kunlar from groups where id = 'GJ2') <> '{1,3,5}' then raise exception 'XATO: joriy kunlar yangilanmadi'; end if;

  -- Oy darslari: chegara oyida eski + yangi jadval
  select count(*) into v_soni from generate_series(date_trunc('month', v_dan)::date, v_dan - 1, interval '1 day') k
  where guruh_dars_kuni('GJ2', k::date);
  if v_soni <> (v_dan - date_trunc('month', v_dan)::date) - (select count(*) from dam_kunlar where sana >= date_trunc('month', v_dan)::date and sana < v_dan) then
    raise exception 'XATO: eski jadval kunlari noto''g''ri: %', v_soni;
  end if;
  raise notice 'OK: 0110 — sanadan jadval, blok, o''tgan kunlar, joriy kunlar';
end $$;

-- 0110 — ustoz: faqat o'z guruhi
reset role;
insert into groups (id, nom, subject_id, level_id, teacher_id, boshlanish, tugash, oylik_narx, kunlar)
select 'GU1', l.nom || ' · Sinov · 10:00', l.subject_id, l.id,
       (select id from teachers where profile_id = '33333333-3333-3333-3333-333333333333'),
       '10:00', '11:30', 100000, '{1,3,5}'
from levels l where l.subject_id = 'ingliz-tili' and l.nom = 'Beginner';
insert into groups (id, nom, subject_id, teacher_id, boshlanish, tugash, oylik_narx, kunlar)
values ('GU2', 'Begona', 'ingliz-tili', null, '10:00', '11:30', 100000, '{1,3,5}');
set role authenticated;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
do $$
declare
  v_l bigint;
  v_narx numeric;
begin
  select oylik_narx into v_narx from groups where id = 'GU1';
  v_l := ustoz_bosqich_qosh('GU1', 'Speaking Club');

  perform guruh_ustoz_tahrir('GU1', (select nom from groups where id = 'GU1'), v_l);
  if (select nom from groups where id = 'GU1') <> 'Speaking Club · Sinov · 10:00' then
    raise exception 'XATO: nomdagi bosqich almashmadi: %', (select nom from groups where id = 'GU1');
  end if;

  perform ustoz_bosqich_tahrir(v_l, 'Speaking');
  if (select nom from groups where id = 'GU1') <> 'Speaking · Sinov · 10:00' then raise exception 'XATO: bosqich nomi nomga o''tmadi'; end if;

  perform guruh_ustoz_tahrir('GU1', 'O''zim yozdim', (select id from levels where subject_id = 'ingliz-tili' and nom = 'Beginner'));
  if (select nom from groups where id = 'GU1') <> 'O''zim yozdim' then raise exception 'XATO: ustoz yozgan nom bosildi'; end if;
  if (select oylik_narx from groups where id = 'GU1') <> v_narx then raise exception 'XATO: narx o''zgardi'; end if;

  begin perform guruh_ustoz_tahrir('GU2', 'Buzdim', null); raise exception 'XATO: begona guruh o''zgardi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin perform ustoz_bosqich_qosh('GU2', 'Buzdim'); raise exception 'XATO: begona guruhga bosqich';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin perform guruh_ustoz_tahrir('GU1', 'X', (select id from levels where subject_id = 'matematika' limit 1)); raise exception 'XATO: boshqa yo''nalish bosqichi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin perform ustoz_bosqich_tahrir((select id from levels where subject_id = 'ingliz-tili' and nom = 'Beginner'), 'Buzdim'); raise exception 'XATO: umumiy bosqich o''zgardi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin perform guruh_jadval_ozgartir('GU1', '{2}', bugun_toshkent()); raise exception 'XATO: ustoz kunlarni o''zgartirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;

  perform ustoz_bosqich_ochir(v_l);
  raise notice 'OK: 0110 — ustoz faqat o''z guruhining nomi va bosqichi';
end $$;
reset role;

-- 0111/0122 — 2 kunlik va 3 kunlik guruhda ham N kamida 12 (0122)
do $$
declare
  v_davr text := to_char(bugun_toshkent() - 40, 'YYYY-MM');
  v_kun date;
  v_n2 int;
  v_n3 int;
  v_t text := (select id from teachers where profile_id = '33333333-3333-3333-3333-333333333333');
begin
  insert into groups (id, nom, teacher_id, boshlanish, tugash, oylik_narx, kunlar)
  values ('GM2', 'Ikki kunlik', v_t, '10:00', '11:30', 100000, '{2,4}'),
         ('GM3', 'Uch kunlik', v_t, '12:00', '13:30', 100000, '{1,3,5}');
  v_kun := to_date(v_davr || '-01', 'YYYY-MM-DD');
  insert into enrollments (student_id, group_id, boshlandi) values ('S002', 'GM2', v_kun), ('S002', 'GM3', v_kun);
  insert into lessons (group_id, sana, otkazildi) values ('GM2', v_kun, true), ('GM3', v_kun, true);
  insert into attendance (lesson_id, student_id, holat)
  select l.id, 'S002', 'keldi' from lessons l where l.group_id in ('GM2', 'GM3') and l.sana = v_kun;
  select q.n into v_n2 from maosh_qatorlari(v_davr) q where q.group_id = 'GM2' limit 1;
  select q.n into v_n3 from maosh_qatorlari(v_davr) q where q.group_id = 'GM3' limit 1;
  if v_n2 is null or v_n3 is null then raise exception 'XATO: maosh qatori chiqmadi: %, %', v_n2, v_n3; end if;
  if v_n3 < 12 then raise exception 'XATO: 3 kunlik N 12 dan kam: %', v_n3; end if;
  if v_n2 <> 12 then raise exception 'XATO: 2 kunlik N 12 emas: %', v_n2; end if;
  raise notice 'OK: 0122 — 2 kunlik N=%, 3 kunlik N=%', v_n2, v_n3;
end $$;
reset request.jwt.claim.sub;

-- 0112 — maosh to'lovlari
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$
declare
  v_davr text := to_char(bugun_toshkent() - 100, 'YYYY-MM');
  v_t text := (select id from teachers where profile_id = '33333333-3333-3333-3333-333333333333');
  v_id bigint;
  v_xar int;
begin
  perform maosh_tolov_qosh('ustoz', v_t, v_davr, 'avans', 100000, bugun_toshkent(), 'sinov');
  if not exists (select 1 from xarajatlar where toifa = 'maosh' and summa = 100000 and sana = bugun_toshkent() and not bekor) then
    raise exception 'XATO: avans xarajatga tushmadi';
  end if;
  begin
    perform maosh_tolov_qosh('ustoz', v_t, v_davr, 'maosh', 50000, bugun_toshkent(), null);
    raise exception 'XATO: tasdiqsiz ustoz maoshi kiritildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  begin
    perform maosh_tolov_qosh('ustoz', v_t, v_davr, 'avans', 50000, bugun_toshkent() + 1, null);
    raise exception 'XATO: kelgusi sana qabul qilindi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  if (select qoldi from maosh_tolov_holati(v_davr) where tur = 'ustoz' and kim = v_t) is distinct from
     (select yakuniy - 100000 from ustoz_maosh(v_davr) where teacher_id = v_t) then
    raise exception 'XATO: qoldi noto''g''ri';
  end if;
  -- Xarajat bekor bo'lsa, to'lov ham
  select id into v_id from maosh_tolovlar where teacher_id = v_t and davr = v_davr and not bekor;
  update xarajatlar set bekor = true, bekor_sabab = 'sinov' where id = (select xarajat_id from maosh_tolovlar where id = v_id);
  if not (select bekor from maosh_tolovlar where id = v_id) then raise exception 'XATO: to''lov bekor bo''lmadi'; end if;
  raise notice 'OK: 0112 — avans, tasdiqsiz maosh bloki, qoldi, bekor';
end $$;
set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
do $$
begin
  begin
    perform maosh_tolov_qosh('ustoz', app_teacher_id(), '2026-01', 'avans', 1000, bugun_toshkent(), null);
    raise exception 'XATO: ustoz o''ziga to''lov kiritdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  raise notice 'OK: 0112 — ustoz to''lov kirita olmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;
do $$
declare
  v_davr text := to_char(bugun_toshkent() - 100, 'YYYY-MM');
  v_t text := (select id from teachers where profile_id = '33333333-3333-3333-3333-333333333333');
  v_oldin numeric;
begin
  v_oldin := (select coalesce(sum(summa), 0) from xarajatlar where not bekor);
  perform maosh_tasdiqla(v_davr);
  if (select coalesce(sum(summa), 0) from xarajatlar where not bekor) <> v_oldin then
    raise exception 'XATO: tasdiq xarajat yozdi';
  end if;
  -- Oyni qayta ochamiz: v_davr sanaga bog'liq (bugun−100) va keyingi testlar (0118, 2026-08) qulfga urilmasin
  perform maosh_qayta_och(v_davr, 'test');
  raise notice 'OK: 0112 — tasdiq xarajat yozmaydi';
end $$;
reset request.jwt.claim.sub;

-- 0114 — xato lid
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$
declare v_id uuid; v_oldin numeric;
begin
  insert into leads (ism, telefon, manba) values ('Xato Lid', '+998901112233', 'boshqa') returning id into v_id;
  update leads set holat = 'rad', sabab = 'sinov' where id = v_id;
  v_oldin := (select count(*) from hisobot_royxat('lid', null, null, bugun_toshkent(), bugun_toshkent()));
  perform lid_xato_belgila(v_id, 'Ikki marta kiritilgan');
  if (select holat::text from leads where id = v_id) <> 'xato' then raise exception 'XATO: belgilanmadi'; end if;
  if (select count(*) from hisobot_royxat('lid', null, null, bugun_toshkent(), bugun_toshkent())) <> v_oldin - 1 then
    raise exception 'XATO: xato lid hisobotda qoldi';
  end if;
  if not exists (select 1 from lid_xatolar() x where x.id = v_id and x.sabab = 'Ikki marta kiritilgan') then
    raise exception 'XATO: ro''yxatda yo''q';
  end if;
  perform lid_xato_qaytar(v_id);
  if (select holat::text from leads where id = v_id) <> 'rad' or (select sabab from leads where id = v_id) <> 'sinov' then
    raise exception 'XATO: oldingi holat qaytmadi';
  end if;
  perform lid_xato_belgila(v_id, 'Yana');
  begin
    perform lid_xato_ochir(v_id);
    raise exception 'XATO: admin butunlay o''chirdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  if not exists (select 1 from leads where id = v_id) then raise exception 'XATO: lid o''chib ketdi'; end if;
  raise notice 'OK: 0114 — belgilash, hisobotdan chiqish, qaytarish, admin o''chira olmaydi';
end $$;
set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';
do $$
declare v_id uuid := (select id from leads where ism = 'Xato Lid');
begin
  perform lid_xato_ochir(v_id);
  if exists (select 1 from leads where ism = 'Xato Lid') then raise exception 'XATO: o''chmadi'; end if;
  raise notice 'OK: 0114 — direktor o''chiradi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0115 — to'lov usuli va vazifa turi ro'yxatdan
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
do $$
declare v_id bigint;
begin
  insert into royxatlar (tur, kalit, nom) values ('tolov_usul', 'uzum', 'Uzum');
  insert into payments (student_id, summa, usul, davr, sana, tasdiqlangan, manba, qabul_qildi) values ('S002', 1000, 'uzum', to_char(bugun_toshkent(), 'YYYY-MM'), bugun_toshkent(), false, 'crm', auth.uid()) returning id into v_id;
  begin
    insert into payments (student_id, summa, usul, davr, sana, tasdiqlangan, manba, qabul_qildi) values ('S002', 1000, 'yoq_usul', to_char(bugun_toshkent(), 'YYYY-MM'), bugun_toshkent(), false, 'crm', auth.uid());
    raise exception 'XATO: ro''yxatda yo''q usul qabul qilindi';
  exception when others then if sqlerrm not like 'Bu variant%' then raise; end if; end;
  update royxatlar set faol = false where tur = 'tolov_usul' and kalit = 'uzum';
  begin
    insert into payments (student_id, summa, usul, davr, sana, tasdiqlangan, manba, qabul_qildi) values ('S002', 1000, 'uzum', to_char(bugun_toshkent(), 'YYYY-MM'), bugun_toshkent(), false, 'crm', auth.uid());
    raise exception 'XATO: yashirilgan usul qabul qilindi';
  exception when others then if sqlerrm not like 'Bu variant%' then raise; end if; end;
  begin
    update royxatlar set faol = false where tur = 'tolov_usul' and kalit = 'naqd';
    raise exception 'XATO: naqd yashirildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  if not exists (select 1 from jsonb_array_elements(tushum_hisobot(bugun_toshkent(), bugun_toshkent()) -> 'usul') x where x ->> 'nom' = 'uzum') then
    raise exception 'XATO: yangi usul hisobotda yo''q';
  end if;
  raise notice 'OK: 0115 — yangi usul, tekshiruv, yashirish, hisobot';
end $$;
reset role;
reset request.jwt.claim.sub;


-- 0119 — sinovdagi bola guruhini o'tgan sana bilan almashtirish
reset role;
reset request.jwt.claim.sub;
do $$
declare v_lid uuid; v_dars uuid; v_b date := bugun_toshkent();
begin
  insert into leads (ism, telefon, holat, sinov_sana, group_id, created_at)
  values ('Sakrovchi Bola', '+998900000919', 'qongiroq', v_b - 8, 'N01', now() - interval '10 days') returning id into v_lid;
  insert into lessons (group_id, sana) values ('N01', v_b - 8) on conflict do nothing;
  select id into v_dars from lessons where group_id = 'N01' and sana = v_b - 8;
  insert into probniy_davomat (lesson_id, lead_id, holat) values (v_dars, v_lid, 'keldi');
end $$;
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_lid uuid := (select id from leads where ism = 'Sakrovchi Bola'); v_b date := bugun_toshkent(); v_r jsonb;
begin
  begin
    perform sinov_guruh_almashtir(v_lid, 'N02', v_b + 1);
    raise exception 'XATO: kelasi sana qabul qilindi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  v_r := sinov_guruh_almashtir(v_lid, 'N02', v_b - 3);
  if (v_r ->> 'ochirildi')::int <> 1 or exists (select 1 from probniy_davomat where lead_id = v_lid) then
    raise exception 'XATO: eski guruh belgisi o''chmadi (%)', v_r;
  end if;
  if exists (select 1 from jurnal_probniylar('N01', v_b - 30, v_b) j where j.lead_id = v_lid) then
    raise exception 'XATO: eski jurnalda qoldi';
  end if;
  if (select j.dan from jurnal_probniylar('N02', v_b - 30, v_b) j where j.lead_id = v_lid) <> v_b - 3 then
    raise exception 'XATO: yangi jurnal sanasi noto''g''ri';
  end if;
  -- shu guruhda boshlanishni yana orqaga surish
  perform sinov_guruh_almashtir(v_lid, 'N02', v_b - 5);
  if (select j.dan from jurnal_probniylar('N02', v_b - 30, v_b) j where j.lead_id = v_lid) <> v_b - 5 then
    raise exception 'XATO: orqaga surilmadi';
  end if;
  begin
    perform sinov_guruh_almashtir(v_lid, 'N01', v_b - 20);
    raise exception 'XATO: lid kiritilganidan oldingi sana qabul qilindi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  -- o'quvchi bo'lsa — xato
  update leads set student_id = 'S001', holat = 'yozildi' where id = v_lid;
  begin
    perform sinov_guruh_almashtir(v_lid, 'N01', v_b);
    raise exception 'XATO: rasmiy o''quvchi almashtirildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  if (select guruh_dan from leads where id = v_lid) is not null then raise exception 'XATO: guruh_dan tozalanmadi'; end if;
  raise notice 'OK: 0119 — o''tgan sana, eski belgilar o''chadi, orqaga surish, o''quvchiga xato';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0120 — arxivdagi o'quvchiga tuzatish, tahrir, qaytarish ustasi
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_e uuid; v_t bigint; v_yangi uuid; v_tuz numeric;
begin
  select id into v_e from enrollments where student_id = 'S002' and group_id = 'N01' and holat <> 'tugagan';
  perform oquvchi_arxivla('S002', '2026-10-15', 'test uchun arxivga o''tkazildi', 'boshqa');
  -- yopilgan yozilishga tuzatish — o'qigan oyga mumkin, keyingisiga yo'q
  v_t := tuzatish_qosh(v_e, '2026-10', 100000, '1 dars kelgan');
  begin
    perform tuzatish_qosh(v_e, '2026-12', 1000, 'xato oy');
    raise exception 'XATO: o''qimagan oyga tuzatish yozildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  perform tuzatish_tahrir(v_t, 120000, '2 dars kelgan');
  select tuzatish into v_tuz from invoices where enrollment_id = v_e and davr = '2026-10';
  if v_tuz is distinct from 120000 or (select sabab from tuzatishlar where id = v_t) <> '2 dars kelgan' then
    raise exception 'XATO: tahrir hisobga tushmadi (%)', v_tuz;
  end if;
  -- qaytarish: chiqqan kundan oldin — xato; keyin — yangi yozilish chegirmasi bilan
  begin
    perform oquvchi_qaytar('S002', 'N01', '2026-10-10', '{}'::jsonb);
    raise exception 'XATO: chiqqan kundan oldingi qaytish qabul qilindi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  v_yangi := oquvchi_qaytar('S002', 'N01', '2026-11-02', '{"chegirma_summa": 50000, "chegirma_sabab": "qaytdi"}'::jsonb);
  if (select holat from students where id = 'S002') <> 'faol' then raise exception 'XATO: faol bo''lmadi'; end if;
  if not exists (select 1 from enrollments where id = v_yangi and boshlandi = '2026-11-02' and holat <> 'tugagan' and chegirma_summa = 50000) then
    raise exception 'XATO: yangi yozilish noto''g''ri';
  end if;
  if (select holat from enrollments where id = v_e) <> 'tugagan' then raise exception 'XATO: eski yozilish ochilib ketdi'; end if;
  -- guruhsiz qaytarish
  perform oquvchi_arxivla('S002', '2026-11-03', 'test uchun arxivga o''tkazildi', 'boshqa');
  perform oquvchi_qaytar('S002', null, null, '{}'::jsonb);
  if (select holat from students where id = 'S002') <> 'faol'
     or exists (select 1 from enrollments where student_id = 'S002' and holat <> 'tugagan') then
    raise exception 'XATO: guruhsiz qaytarish noto''g''ri';
  end if;
  raise notice 'OK: 0120 — arxivda tuzatish va tahrir, qaytarish (guruh+sana+chegirma, guruhsiz)';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  begin
    perform tuzatish_tahrir((select min(id) from tuzatishlar), 1, 'x');
    raise exception 'XATO: ustoz tuzatishni tahrirladi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  raise notice 'OK: 0120 — ustoz tuzatishni tahrirlay olmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;


-- 0118 — doimiy ushlanma/qo'shimcha (soliq): tur, ustozga summa, oy oralig'i, tasdiq nusxasi
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_oldin numeric; v_keyin numeric; v_tur bigint; v_r record;
begin
  select yakuniy into v_oldin from ustoz_maosh('2026-08') where teacher_id = 'U01';
  insert into maosh_turlar (nom, ishora) values ('Soliq', -1) returning id into v_tur;
  insert into maosh_doimiy (teacher_id, tur_id, summa, dan) values ('U01', v_tur, 300000, '2026-08');
  select * into v_r from ustoz_maosh('2026-08') where teacher_id = 'U01';
  if v_r.yakuniy <> v_oldin - 300000 or v_r.doimiy <> -300000 or v_r.doimiy_tafsilot -> 0 ->> 'nom' <> 'Soliq' then
    raise exception 'XATO: soliq ayirilmadi (% → %, %)', v_oldin, v_r.yakuniy, v_r.doimiy_tafsilot;
  end if;
  -- oralig'idan tashqari oy
  update maosh_doimiy set dan = '2026-09' where teacher_id = 'U01';
  select yakuniy into v_keyin from ustoz_maosh('2026-08') where teacher_id = 'U01';
  if v_keyin <> v_oldin then raise exception 'XATO: oraliqdan tashqari oyda ayirildi'; end if;
  update maosh_doimiy set dan = '2026-08' where teacher_id = 'U01';
  -- o'chirilgan tur qo'llanmaydi
  update maosh_turlar set faol = false where id = v_tur;
  select yakuniy into v_keyin from ustoz_maosh('2026-08') where teacher_id = 'U01';
  if v_keyin <> v_oldin then raise exception 'XATO: o''chirilgan tur qo''llandi'; end if;
  update maosh_turlar set faol = true where id = v_tur;
  raise notice 'OK: 0118 — soliq ayiriladi, oy oralig''i, faol emas tur';
end $$;

set request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';   -- ustoz
do $$
begin
  if (select count(*) from maosh_doimiy) > 0 or (select count(*) from maosh_turlar) > 0 then
    raise exception 'XATO: ustoz sozlamalarni ko''rdi';
  end if;
  if (select doimiy from ustoz_maosh('2026-08') where teacher_id = 'U01') <> -300000 then
    raise exception 'XATO: ustoz o''z soliqini maoshida ko''rmadi';
  end if;
  begin
    insert into maosh_turlar (nom, ishora) values ('Bonusim', 1);
    raise exception 'XATO: ustoz tur yaratdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if; end;
  raise notice 'OK: 0118 — ustoz sozlamani o''zgartira olmaydi, o''z maoshida ko''radi';
end $$;

set request.jwt.claim.sub = '66666666-6666-6666-6666-666666666666';   -- direktor
do $$
declare v_yak numeric;
begin
  select yakuniy into v_yak from ustoz_maosh('2026-08') where teacher_id = 'U01';
  perform maosh_tasdiqla('2026-08');
  update maosh_doimiy set summa = 1 where teacher_id = 'U01';
  if (select doimiy from maosh_tasdiq where davr = '2026-08' and teacher_id = 'U01') <> -300000
     or (select yakuniy from ustoz_maosh('2026-08') where teacher_id = 'U01') <> v_yak then
    raise exception 'XATO: tasdiqlangan oy nusxasi o''zgardi';
  end if;
  perform maosh_qayta_och('2026-08', 'test');
  delete from maosh_doimiy where teacher_id = 'U01';
  raise notice 'OK: 0118 — tasdiqda nusxa, keyingi o''zgarish eski oyga tegmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;

-- 0122 — maosh: N kamida 12 hamma guruhga (2 kunlik ham)
do $$
begin
  if exists (select 1 from maosh_qatorlari(to_char(bugun_toshkent(), 'YYYY-MM')) where n < 12) then
    raise exception 'XATO: N 12 dan kam qator bor';
  end if;
  raise notice 'OK: 0122 — N kamida 12';
end $$;

-- 0132 — guruhdan chiqarish: oxirgi faol fanda o'quvchi ham arxivga
do $$
declare v_e uuid; v_n text;
begin
  insert into students (id, fish, qoshilgan_sana) values ('S932', 'Chiqarish Sinov', '2026-09-01');
  insert into enrollments (student_id, group_id, boshlandi) values ('S932', 'N01', '2026-09-01'), ('S932', 'N02', '2026-09-01');
  perform set_config('request.jwt.claim.sub', (select id::text from profiles where rol = 'admin' limit 1), true);
  select id into v_e from enrollments where student_id = 'S932' and group_id = 'N01';
  v_n := guruhdan_chiqar(v_e, '2026-10-31');
  if v_n <> 'fan' or (select holat from students where id = 'S932') <> 'faol' then
    raise exception 'XATO: 0132 — birinchi fanda o''quvchi arxivga o''tmasligi kerak (%)', v_n;
  end if;
  select id into v_e from enrollments where student_id = 'S932' and group_id = 'N02';
  v_n := guruhdan_chiqar(v_e, '2026-10-31');
  if v_n <> 'oquvchi' or (select holat from students where id = 'S932') <> 'ketgan'
     or (select arxiv_sana from students where id = 'S932') <> '2026-10-31' then
    raise exception 'XATO: 0132 — oxirgi fanda o''quvchi arxivga o''tishi kerak (%)', v_n;
  end if;
  raise notice 'OK: 0132 — oxirgi fan chiqarilganda o''quvchi arxivga';
end $$;

\echo '--- 0137: davomat faqat keldi/kelmadi, davomat_vaqti bir marta yoziladi ---'
reset role;
do $$
declare v_l uuid; v_t1 timestamptz; v_t2 timestamptz; v_ok boolean := false;
begin
  if (select array_agg(e::text order by e) from unnest(enum_range(null::attendance_status)) e)
     <> array['keldi', 'kelmadi'] then
    raise exception 'XATO: 0137 — attendance_status faqat keldi/kelmadi bo''lishi kerak';
  end if;
  begin
    perform 'kechikdi'::attendance_status;
  exception when invalid_text_representation then v_ok := true;
  end;
  if not v_ok then raise exception 'XATO: 0137 — kechikdi qabul qilinmasligi kerak'; end if;

  insert into students (id, fish) values ('S937', 'Davomat Vaqti');
  insert into enrollments (student_id, group_id, boshlandi) values ('S937', 'N02', '2020-01-01');
  insert into lessons (group_id, sana) values ('N02', '2020-03-02') returning id into v_l;
  -- guruhdagi boshqa faol o'quvchilar ham bor — avval faqat bittasi belgilanadi
  insert into attendance (lesson_id, student_id, holat) values (v_l, 'S937', 'keldi');
  if (select count(*) from enrollments e where e.group_id = 'N02' and e.holat = 'faol' and e.boshlandi <= '2020-03-02') > 1
     and (select davomat_vaqti from lessons where id = v_l) is not null then
    raise exception 'XATO: 0137 — to''liq bo''lmagan davomatda vaqt yozilmasligi kerak';
  end if;
  insert into attendance (lesson_id, student_id, holat)
  select v_l, e.student_id, 'kelmadi' from enrollments e
   where e.group_id = 'N02' and e.holat = 'faol' and e.boshlandi <= '2020-03-02'
     and (e.tugadi is null or e.tugadi >= '2020-03-02') and e.student_id <> 'S937';
  select davomat_vaqti into v_t1 from lessons where id = v_l;
  if v_t1 is null then raise exception 'XATO: 0137 — to''liq davomatda vaqt yozilishi kerak'; end if;
  perform pg_sleep(0.01);
  update attendance set holat = 'kelmadi' where lesson_id = v_l and student_id = 'S937';
  select davomat_vaqti into v_t2 from lessons where id = v_l;
  if v_t2 <> v_t1 then raise exception 'XATO: 0137 — davomat_vaqti o''zgarmasligi kerak'; end if;
  raise notice 'OK: 0137 — 2 holat, davomat_vaqti bir marta';
end $$;

\echo '--- 0138: reyting sozlamalari, ketish izohi, testni qayta topshirish ---'
reset role;
do $$
declare v_ok boolean := false; v_t uuid; v_n uuid;
begin
  if (reyting_sozlama() -> 'oquvchi_oylik' ->> 'test')::int <> 50 or (reyting_sozlama() ->> 'oylik_sana')::int <> 6 then
    raise exception 'XATO: 0138 — standart sozlama noto''g''ri: %', reyting_sozlama();
  end if;
  begin
    perform reyting_sozlama_saqla(jsonb_build_object('oquvchi_oylik', jsonb_build_object('test', 50, 'davomat', 30, 'woblar', 30)));
  exception when others then v_ok := sqlerrm like '%yig''indisi 100%';
  end;
  if not v_ok then raise exception 'XATO: 0138 — yig''indisi 110 bo''lgan vazn saqlandi'; end if;
  perform reyting_sozlama_saqla(jsonb_build_object('oquvchi_haftalik', jsonb_build_object('davomat', 70, 'woblar', 30)));
  if (reyting_sozlama() -> 'oquvchi_haftalik' ->> 'davomat')::int <> 70 then
    raise exception 'XATO: 0138 — to''g''ri vazn saqlanmadi';
  end if;
  perform reyting_sozlama_saqla(jsonb_build_object('oquvchi_haftalik', jsonb_build_object('davomat', 60, 'woblar', 40)));

  if not ketish_izoh_yaroqli('Oilasi boshqa shaharga ko''chdi') or ketish_izoh_yaroqli('vaqt yo''q') then
    raise exception 'XATO: 0138 — izoh tekshiruvi noto''g''ri';
  end if;
  if not (select ustozga_bogliq from royxatlar where tur = 'ketish_sabab' and kalit = 'ustoz') then
    raise exception 'XATO: 0138 — "ustoz" sababi ustozga bog''liq bo''lishi kerak';
  end if;

  insert into oylik_testlar (group_id, davr, turi) values ('N01', '2019-01', 'foiz') returning id into v_t;
  insert into oylik_test_natijalar (test_id, student_id, keldi, elon_qilingan) values (v_t, 'S001', false, true) returning id into v_n;
  perform oylik_qayta_ruxsat(v_n, 'kasal edi');
  if not (select qayta and not elon_qilingan from oylik_test_natijalar where id = v_n)
     or (select count(*) from oylik_test_tarix where natija_id = v_n) <> 1 then
    raise exception 'XATO: 0138 — qayta topshirish ruxsati ishlamadi';
  end if;
  update oylik_test_natijalar set keldi = true, ball = 80 where id = v_n;
  if (select foiz from oylik_test_natijalar where id = v_n) <> 80 then
    raise exception 'XATO: 0138 — qayta topshirilgan natija foizi';
  end if;
  raise notice 'OK: 0138 — sozlama, izoh, qayta topshirish';
end $$;

\echo '--- 0139: o''quvchi reytingi — formula, oxirgi dars, yangi, o''rinlar ---'
reset role;
do $$
declare v_d bigint; v_t uuid; l uuid[]; r record; v_fan text;
begin
  select subject_id into v_fan from groups where subject_id is not null limit 1;
  insert into groups (id, nom, subject_id, boshlanish, tugash, oylik_narx, kunlar)
  values ('RT1', 'Reyting sinov', v_fan, '10:00', '11:30', 100000, '{1,3,5}');
  insert into students (id, fish) values ('SR1', 'Reyting Bir'), ('SR2', 'Reyting Ikki'), ('SR3', 'Reyting Uch');
  insert into enrollments (student_id, group_id, boshlandi) values
    ('SR1', 'RT1', '2020-04-01'), ('SR2', 'RT1', '2020-04-01'), ('SR3', 'RT1', '2020-05-09');
  with x as (
    insert into lessons (group_id, sana, otkazildi)
    select 'RT1', s, true from unnest(array['2020-05-04','2020-05-06','2020-05-08','2020-05-11','2020-05-13']::date[]) s
    returning id, sana)
  select array_agg(id order by sana) into l from x;

  insert into attendance (lesson_id, student_id, holat)
  select i, 'SR1', 'keldi' from unnest(l) i;
  insert into attendance (lesson_id, student_id, holat)
  select l[k], 'SR2', case when k = 5 then 'kelmadi' else 'keldi' end::attendance_status from generate_series(1, 5) k;
  insert into attendance (lesson_id, student_id, holat) values (l[4], 'SR3', 'keldi'), (l[5], 'SR3', 'keldi');

  insert into woblr (student_id, lesson_id, ball) values ('SR1', l[1], 2), ('SR1', l[5], 4), ('SR2', l[1], 3);
  insert into woblr (student_id, lesson_id, ball, group_id) values ('SR2', null, 10, 'RT1');  -- darsdan tashqari — kirmaydi

  insert into oylik_testlar (group_id, davr, turi) values ('RT1', '2020-05', 'foiz') returning id into v_t;
  insert into oylik_test_natijalar (test_id, student_id, keldi, ball) values (v_t, 'SR1', true, 80), (v_t, 'SR2', false, null);

  v_d := reyting_hisobla('oylik', '2020-05-15');
  select * into r from oquvchi_reyting where davr_id = v_d and student_id = 'SR1';
  if r.davomat <> 100 or r.woblar_bolinuvchi <> 4 or r.woblar <> 50 or r.test <> 80 or r.umumiy <> 80 or r.orin_guruh <> 1 then
    raise exception 'XATO: 0139 — SR1 oylik: %', row_to_json(r);
  end if;
  select * into r from oquvchi_reyting where davr_id = v_d and student_id = 'SR2';
  -- oxirgi darsga kelmagan — bo'luvchidan ayirilmaydi; testga kelmagan = 0
  if r.davomat <> 80 or r.woblar_bolinuvchi <> 4 or r.woblar <> 25 or r.test <> 0 or r.umumiy <> 29 or r.orin_guruh <> 2 then
    raise exception 'XATO: 0139 — SR2 oylik: %', row_to_json(r);
  end if;
  select * into r from oquvchi_reyting where davr_id = v_d and student_id = 'SR3';
  if not r.yangi or r.orin_guruh is not null or r.darslar <> 2 then
    raise exception 'XATO: 0139 — SR3 yangi bo''lishi kerak: %', row_to_json(r);
  end if;

  -- haftalik: hamma kelgan darslar bo'luvchida
  v_d := reyting_hisobla('haftalik', '2020-05-06');
  select * into r from oquvchi_reyting where davr_id = v_d and student_id = 'SR2';
  if r.woblar_bolinuvchi <> 3 or r.woblar <> 33.3 or r.umumiy <> 73.3 or r.orin_guruh <> 1 or r.test is not null then
    raise exception 'XATO: 0139 — SR2 haftalik: %', row_to_json(r);
  end if;
  if (select orin_guruh from oquvchi_reyting where davr_id = v_d and student_id = 'SR1') <> 2 then
    raise exception 'XATO: 0139 — SR1 haftalik o''rni';
  end if;

  -- qayta hisoblash — yangi davr qatori ochilmaydi
  if reyting_hisobla('haftalik', '2020-05-10') <> v_d then
    raise exception 'XATO: 0139 — qayta hisoblash yangi davr ochdi';
  end if;
  begin
    perform reyting_hisobla('oylik', bugun_toshkent());
    raise exception 'XATO: 0139 — tugamagan oy hisoblandi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0139 — o''quvchi reytingi formulasi';
end $$;

\echo '--- 0140: ustoz reytingi — kechikish, intizom, ushlash, test, davomat ---'
reset role;
do $$
declare v_d bigint; l uuid[]; r record; v_eski jsonb := reyting_sozlama(); v_h bigint;
begin
  perform reyting_sozlama_saqla(jsonb_build_object('boshlanish_sana', '2020-01-01'));
  insert into teachers (id, ism) values ('UR1', 'Reyting Ustoz');
  update groups set teacher_id = 'UR1' where id = 'RT1';
  select array_agg(id order by sana) into l from lessons where group_id = 'RT1';

  insert into students (id, fish) values ('SR4', 'Reyting Tort'), ('SR5', 'Reyting Besh');
  insert into enrollments (student_id, group_id, boshlandi, tugadi, holat, ketish_sababi) values
    ('SR4', 'RT1', '2020-04-01', '2020-05-09', 'tugagan', 'kochdi'),   -- bog'liq emas: 0,25
    ('SR5', 'RT1', '2020-04-01', '2020-05-07', 'tugagan', null);       -- 1 darsga kelgan: sanalmaydi
  insert into attendance (lesson_id, student_id, holat) values
    (l[1], 'SR4', 'keldi'), (l[2], 'SR4', 'keldi'), (l[3], 'SR4', 'keldi'), (l[1], 'SR5', 'keldi');

  -- davomat: 4 dars o'z kunida, 5-si keyingi kuni
  update lessons set davomat_vaqti = ((sana + time '12:00') at time zone 'Asia/Tashkent') where id = any(l[1:4]);
  update lessons set davomat_vaqti = ((sana + 1 + time '12:00') at time zone 'Asia/Tashkent') where id = l[5];

  insert into ustoz_kechikish (sana, group_id, teacher_id, daqiqa) values ('2020-05-06', 'RT1', 'UR1', 10);
  insert into nazorat_hodisalar (turi, sana, teacher_id, group_id, tafsilot, kalit) values
    ('woblar_berilmadi', '2020-05-10', 'UR1', 'RT1', 'sinov', 'rt-1'),
    ('woblar_berilmadi', '2020-05-11', 'UR1', 'RT1', 'sinov', 'rt-2'),
    ('ustoz_kechikdi', '2020-05-06', 'UR1', 'RT1', 'sinov', 'rt-3');
  update nazorat_hodisalar set holat = 'yopildi' where kalit = 'rt-2';
  insert into ogohlantirishlar (teacher_id, davr, matn, created_at) values ('UR1', '2020-05', 'sinov', '2020-05-12 10:00+05');

  v_d := reyting_hisobla('oylik', '2020-05-15');
  select * into r from ustoz_reyting where davr_id = v_d and teacher_id = 'UR1';
  -- test (80+0+0)/3=26.7 · ushlash 100×(1−0,25/5)=95 · kechikish (4×100+50)/5=90
  -- hodisa: nazorat 1 + ogohlantirish 1 + davomat kech 1 + test natijasi kech 1 = 4 → 60
  -- davomat 15/16 = 93.8 · umumiy (26.7×40+95×25+90×15+60×10+93.8×10)/100 = 63.3
  if r.test <> 26.7 or r.oquvchilar <> 5 or r.ketish <> 0.25 or r.ushlash <> 95 or r.kechikish <> 90
     or r.hodisalar <> 4 or r.intizom <> 60 or r.davomat <> 93.8 or r.umumiy <> 63.3 or r.orin <> 1 then
    raise exception 'XATO: 0140 — ustoz oylik: %', row_to_json(r);
  end if;

  -- test o'tkazilmagan guruh: test 0 va intizomga +1 hodisa (natija kechikishi o'rniga)
  delete from oylik_testlar where group_id = 'RT1' and davr = '2020-05';
  v_d := reyting_hisobla('oylik', '2020-05-15');
  select * into r from ustoz_reyting where davr_id = v_d and teacher_id = 'UR1';
  if r.test <> 0 or r.hodisalar <> 4 or (r.tafsilot ->> 'test_yoq')::int <> 1 then
    raise exception 'XATO: 0140 — testsiz guruh: %', row_to_json(r);
  end if;

  -- haftalik (04–10.05): kechikish 40, intizom 30, davomat 30; test yo'q
  v_h := reyting_hisobla('haftalik', '2020-05-06');
  select * into r from ustoz_reyting where davr_id = v_h and teacher_id = 'UR1';
  -- darslar 3: (100+50+100)/3=83.3 · hodisa: nazorat 1 (10.05) → 90 · davomat 3 dars: 2+2+2+0+... belgilar
  if r.test is not null or r.darslar <> 3 or r.kechikish <> 83.3 or r.hodisalar <> 1 or r.intizom <> 90 then
    raise exception 'XATO: 0140 — ustoz haftalik: %', row_to_json(r);
  end if;

  perform reyting_sozlama_saqla(v_eski);
  raise notice 'OK: 0140 — ustoz reytingi formulasi';
end $$;

\echo '--- 0139/0140: huquq — ustoz reytingi faqat rahbariyatga ---'
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
begin
  begin
    perform * from reyting_ustozlar((select max(id) from reyting_davrlar));
    raise exception 'XATO: 0140 — qabulxona ustoz reytingini ko''rdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if exists (select 1 from ustoz_reyting) then
    raise exception 'XATO: 0140 — ustoz_reyting jadvali qabulxonaga ochiq';
  end if;
  begin
    perform reyting_hisobla('haftalik', '2020-05-06');
    raise exception 'XATO: 0139 — qabulxona reytingni hisobladi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0140 — huquqlar';
end $$;
reset role;

\echo '--- 0139: sinov davri — o''quvchi reytingi faqat rahbariyatga ---'
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona (rahbariyat emas)
do $$
declare v_d bigint := (select max(id) from reyting_davrlar where tur = 'oylik');
begin
  if reyting_ochiqmi() then raise exception 'XATO: 0139 — sinov davrida qabulxonaga ochiq'; end if;
  begin
    perform * from reyting_guruh(v_d, 'RT1');
    raise exception 'XATO: 0139 — yopiq reyting ko''rindi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if exists (select 1 from oquvchi_reyting) then
    raise exception 'XATO: 0139 — oquvchi_reyting jadvali qabulxonaga ochiq';
  end if;
  raise notice 'OK: 0139 — sinov davrida yopiq';
end $$;
reset role;
reset request.jwt.claim.sub;
do $$ begin perform reyting_sozlama_saqla(jsonb_build_object('oquvchiga_ochiq', true)); end $$;
set role authenticated;
set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
do $$
begin
  if not reyting_ochiqmi() then raise exception 'XATO: 0139 — sozlama yoqilganda ochilmadi'; end if;
  raise notice 'OK: 0139 — sozlama yoqilganda ochiladi';
end $$;
reset role;
reset request.jwt.claim.sub;
do $$ begin perform reyting_sozlama_saqla(jsonb_build_object('oquvchiga_ochiq', false)); end $$;

-- ============================================================
--  0147 — kelmagan darslar bo'yicha avtomatik tuzatish
-- ============================================================
\echo '--- 0147: dars bo''yicha tuzatish va ustoz oyligi ---'
reset role;
reset request.jwt.claim.sub;
insert into teacher_salaries (teacher_id, qiymati) values ('U02', 650000)
  on conflict (teacher_id) do update set qiymati = excluded.qiymati;
insert into groups (id, nom, subject_id, teacher_id, boshlanish, tugash, kun_turi, oylik_narx) values
  ('TZ1', 'Tuzatish test', 'ingliz-tili', 'U02', '15:00', '16:30', 'toq', 650000);
insert into students (id, fish, qoshilgan_sana) values
  ('TZA', 'Tuz Bir', '2026-09-01'), ('TZB', 'Tuz Ikki', '2026-09-01'),
  ('TZC', 'Tuz Uch', '2026-09-01'), ('TZD', 'Tuz Tort', '2026-09-01'), ('TZE', 'Tuz Besh', '2026-09-01'),
  ('TZG', 'Tuz Olti', '2026-09-01');
create temp table _tz as
  select row_number() over (order by k) as i, k::date as sana
  from generate_series('2026-09-01'::date, '2026-09-30', '1 day') k, groups g
  where g.id = 'TZ1' and guruh_dars_kunimi(g.kunlar, k::date);
delete from _tz where i > 13;
insert into lessons (group_id, sana, otkazildi) select 'TZ1', sana, true from _tz;
insert into enrollments (student_id, group_id, boshlandi)
  select s, 'TZ1', '2026-09-01' from unnest(array['TZA', 'TZB', 'TZC', 'TZD', 'TZE', 'TZG']) s;
-- TZA: 5 kelmadi · TZB: 3, 7 · TZC: 4-5-6 ketma-ket · TZD: 9 kelmadi, 13 belgilanmagan
insert into attendance (lesson_id, student_id, holat)
  select l.id, s.id, case
    when s.id = 'TZA' and k.i = 5 then 'kelmadi'
    when s.id = 'TZB' and k.i in (3, 7) then 'kelmadi'
    when s.id = 'TZC' and k.i in (4, 5, 6) then 'kelmadi'
    when s.id = 'TZD' and k.i = 9 then 'kelmadi'
    when s.id in ('TZE', 'TZG') and k.i in (2, 4) then 'kelmadi'
    else 'keldi' end::attendance_status
  from _tz k join lessons l on l.group_id = 'TZ1' and l.sana = k.sana
  cross join (values ('TZA'), ('TZB'), ('TZC'), ('TZD'), ('TZE'), ('TZG')) s(id)
  where not (s.id = 'TZD' and k.i = 13);
insert into invoices (enrollment_id, davr, summa)
  select e.id, '2026-09', 550000 from enrollments e where e.group_id = 'TZ1';

do $$
declare
  v_e    uuid;
  v_r    jsonb;
  v_l    uuid;
  v_t    bigint;
  v_inv  numeric;
begin
  -- Qarz va hisob-faktura jami — eski tuzatishlar tegilmaganini tekshirish uchun
  select coalesce(sum(tuzatish), 0) into v_inv from invoices where enrollment_id not in
    (select id from enrollments where group_id = 'TZ1');
  if exists (select 1 from tuzatishlar where turi <> 'qolda') then
    raise exception 'XATO: 0147 — eski tuzatish qolda deb belgilanmadi';
  end if;

  -- Formula (Jamshid 28.11): round(550 000 / 13) × 2 = 42 308 × 2 = 84 616 (TZB, oy to'liq to'langan → naqd)
  select id into v_e from enrollments where student_id = 'TZB' and group_id = 'TZ1';
  insert into payments (student_id, enrollment_id, sana, davr, summa, usul)
  values ('TZB', v_e, bugun_toshkent(), '2026-09', 550000, 'naqd');
  v_r := tuzatish_darslar_qosh(v_e, '2026-09',
           array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i in (3, 7)),
           'kasal', 'naqd');
  -- bir dars 42 307,69 → 42 308 (round), summa = 42 308 × 2 — ko'rsatilgan raqam bilan bir xil
  if (v_r ->> 'summa')::numeric <> 84616 or (v_r ->> 'n')::int <> 13 or (v_r ->> 'bir_dars')::numeric <> 42308
     or (v_r ->> 'summa')::numeric <> (v_r ->> 'bir_dars')::numeric * 2 then
    raise exception 'XATO: 0147 — summa % (kutilgan 84616), n %, bir dars % (kutilgan 42308)', v_r ->> 'summa', v_r ->> 'n', v_r ->> 'bir_dars';
  end if;
  if (select summa from invoices where enrollment_id = v_e and davr = '2026-09') <> 550000 - 84616 then
    raise exception 'XATO: 0147 — hisob-faktura kamaymadi';
  end if;
  if (select summa from payments where enrollment_id = v_e and qaytarish) <> -84616 or (v_r ->> 'qaytarildi')::numeric <> 84616 then
    raise exception 'XATO: 0147 — naqd qaytarish manfiy to''lov yozilmadi';
  end if;
  if not (select tasdiqlangan and tasdiqladi is null from payments where enrollment_id = v_e and qaytarish) then
    raise exception 'XATO: 0147 — naqd qaytarish tasdiq navbatiga tushdi';
  end if;
  if not exists (select 1 from bildirishnomalar where manba = 'naqd_qaytarish' and filtr ->> 'rol' = 'direktor') then
    raise exception 'XATO: 0147 — direktorga naqd qaytarish xabari ketmadi';
  end if;
  -- Kassa: to'lovlar soniga qaytarish kirmaydi; tushum / qaytarish / sof
  v_r := tushum_hisobot_ichki(bugun_toshkent(), bugun_toshkent());
  if (v_r ->> 'qaytarish')::numeric < 84616
     or (v_r ->> 'sof')::numeric <> (v_r ->> 'tushum')::numeric - (v_r ->> 'qaytarish')::numeric
     or (v_r ->> 'soni')::int <> (select count(*) from payments where not bekor and sana = bugun_toshkent() and summa > 0) then
    raise exception 'XATO: 0147 — kassa hisoboti: %', v_r - 'usul' - 'ustoz' - 'yonalish' - 'kunlar' - 'qilinmagan';
  end if;
  if (kunlik_qoshimcha(bugun_toshkent()) ->> 'soni')::int <> (v_r ->> 'soni')::int then
    raise exception 'XATO: 0147 — kunlik_qoshimcha soni qaytarishni sanadi';
  end if;

  -- Bir sanani ikkinchi marta tanlab bo'lmaydi
  begin
    perform tuzatish_darslar_qosh(v_e, '2026-09',
      array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 3));
    raise exception 'XATO: 0147 — bir dars ikki marta ayirildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  -- Keldi kuni tanlanmaydi
  begin
    perform tuzatish_darslar_qosh(v_e, '2026-09',
      array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 1));
    raise exception 'XATO: 0147 — keldi kuni tanlandi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  -- Belgilanmagan kun tanlanmaydi (TZD, 13-dars)
  select id into v_e from enrollments where student_id = 'TZD' and group_id = 'TZ1';
  begin
    perform tuzatish_darslar_qosh(v_e, '2026-09',
      array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 13));
    raise exception 'XATO: 0147 — belgilanmagan kun tanlandi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  -- Oyna holatlari
  v_r := tuzatish_oyna(v_e, '2026-09');
  if (select count(*) from jsonb_array_elements(v_r -> 'darslar') d where d ->> 'holat' = 'belgilanmagan') <> 1
     or (select count(*) from jsonb_array_elements(v_r -> 'darslar') d where d ->> 'holat' = 'kelmadi') <> 1 then
    raise exception 'XATO: 0147 — oyna holatlari noto''g''ri: %', v_r -> 'darslar';
  end if;

  -- Ustoz: TZD 1 kelmagan, tuzatishsiz → to'liq 650 000
  if (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZD') <> 650000 then
    raise exception 'XATO: 0147 — tuzatishsiz 1 kelmaslik to''liq stavka emas';
  end if;
  -- TZA: 1 kelmagan + tuzatish → 650 000 − 50 000 (12 lik qoida yopib qo'ymaydi)
  select id into v_e from enrollments where student_id = 'TZA' and group_id = 'TZ1';
  select l.id into v_l from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 5;
  v_t := (tuzatish_darslar_qosh(v_e, '2026-09', array[v_l]) ->> 'id')::bigint;
  if (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZA') <> 600000 then
    raise exception 'XATO: 0147 — tuzatilgan dars ustozdan ayirilmadi: %',
      (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZA');
  end if;
  if not exists (select 1 from maosh_ayirmalar('2026-09', 'U02') a where a.student_id = 'TZA' and a.sabab = 'tuzatish' and a.summa = 50000) then
    raise exception 'XATO: 0147 — maosh_ayirmalar tuzatishni ko''rsatmadi';
  end if;
  -- Bekor → dars ustozga qaytadi, sana bo'shaydi
  perform tuzatish_bekor(v_t, 'xato');
  if (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZA') <> 650000
     or (select summa from invoices where enrollment_id = v_e and davr = '2026-09') <> 550000 then
    raise exception 'XATO: 0147 — bekor qilinganda qaytmadi';
  end if;
  v_r := tuzatish_darslar_qosh(v_e, '2026-09', array[v_l]);   -- sana yana bo'sh
  -- round: 550 000 / 13 = 42 307,69 → 42 308 (yuqoriga)
  if (v_r ->> 'summa')::numeric <> 42308
     or (select summa from invoices where enrollment_id = v_e and davr = '2026-09') <> 550000 - 42308 then
    raise exception 'XATO: 0147 — yaxlitlash: % (kutilgan 42308)', v_r ->> 'summa';
  end if;

  -- TZC: ketma-ket 3 dan biri tuzatilsa — ustozdan qo'shimcha ayirilmaydi (10/13 = 500 000)
  select id into v_e from enrollments where student_id = 'TZC' and group_id = 'TZ1';
  select l.id into v_l from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 5;
  -- To'lov yo'q — ortiqcha chiqmaydi, naqd qaytarib bo'lmaydi
  begin
    perform tuzatish_darslar_qosh(v_e, '2026-09', array[v_l], null, 'naqd');
    raise exception 'XATO: 0147 — ortiqcha to''lovsiz naqd qaytarildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  -- Qisman to'langan (530 000): yangi summa 550 000 − 42 308 = 507 692 → faqat 22 308 naqd qaytadi
  insert into payments (student_id, enrollment_id, sana, davr, summa, usul)
  values ('TZC', v_e, bugun_toshkent(), '2026-09', 530000, 'naqd');
  v_r := tuzatish_darslar_qosh(v_e, '2026-09', array[v_l], null, 'naqd');
  if (v_r ->> 'qaytarildi')::numeric <> 22308
     or (select summa from payments where enrollment_id = v_e and qaytarish and not bekor) <> -22308 then
    raise exception 'XATO: 0147 — qisman to''langan oyda naqd qaytarish: %', v_r ->> 'qaytarildi';
  end if;
  if (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZC') <> 500000 then
    raise exception 'XATO: 0147 — ketma-ket kelmaslik + tuzatish ikki marta ayirildi';
  end if;
  if (select count(*) from maosh_ayirmalar('2026-09', 'U02') a where a.student_id = 'TZC') <> 3 then
    raise exception 'XATO: 0147 — bitta sana ikki sabab bilan chiqdi';
  end if;

  -- Jami ortiqcha (Jamshid 28.11): oy to'langan, 1-qayta hisob keyingi oyga (42 308),
  -- 2-sida naqd → jami ortiqcha 42 308 + 42 308 = 84 616 qaytadi
  select id into v_e from enrollments where student_id = 'TZE' and group_id = 'TZ1';
  insert into payments (student_id, enrollment_id, sana, davr, summa, usul)
  values ('TZE', v_e, bugun_toshkent(), '2026-09', 550000, 'naqd');
  perform tuzatish_darslar_qosh(v_e, '2026-09',
    array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 2));
  v_r := tuzatish_darslar_qosh(v_e, '2026-09',
    array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 4), null, 'naqd');
  if (v_r ->> 'summa')::numeric <> 42308 or (v_r ->> 'qaytarildi')::numeric <> 84616
     or (select summa from payments where enrollment_id = v_e and qaytarish and not bekor) <> -84616
     or (select summa from invoices where enrollment_id = v_e and davr = '2026-09')
        - (select sum(summa) from payments where enrollment_id = v_e and not bekor) <> 0 then
    raise exception 'XATO: 0147 — jami ortiqcha naqd: shu safar %, qaytarildi % (kutilgan 84616)', v_r ->> 'summa', v_r ->> 'qaytarildi';
  end if;

  -- Umumiy balans chegarasi: sentabr ortiqchasi (42 308) oktabrda ishlatilgan →
  -- keyingi naqd faqat shu safargi 42 308 ni beradi (oyning jami ortiqchasi 84 616 bo'lsa ham)
  select id into v_e from enrollments where student_id = 'TZG' and group_id = 'TZ1';
  insert into invoices (enrollment_id, davr, summa) values (v_e, '2026-10', 550000);
  insert into payments (student_id, enrollment_id, sana, davr, summa, usul)
  values ('TZG', v_e, bugun_toshkent(), '2026-09', 550000, 'naqd');
  perform tuzatish_darslar_qosh(v_e, '2026-09',
    array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 2));
  insert into payments (student_id, enrollment_id, sana, davr, summa, usul)   -- oktabr: 550 000 − 42 308
  values ('TZG', v_e, bugun_toshkent(), '2026-10', 507692, 'naqd');
  if oquvchi_ortiqcha_balans('TZG') <> 0 then
    raise exception 'XATO: 0147 — TZG balansi 0 bo''lishi kerak: %', oquvchi_ortiqcha_balans('TZG');
  end if;
  v_r := tuzatish_darslar_qosh(v_e, '2026-09',
    array(select l.id from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 4), null, 'naqd');
  if (v_r ->> 'qaytarildi')::numeric <> 42308
     or (select summa from payments where enrollment_id = v_e and qaytarish and not bekor) <> -42308
     or oquvchi_ortiqcha_balans('TZG') <> 0 then
    raise exception 'XATO: 0147 — ishlatilgan ortiqcha qayta qaytdi: qaytarildi % (kutilgan 42308), balans %',
      v_r ->> 'qaytarildi', oquvchi_ortiqcha_balans('TZG');
  end if;
  -- Balans 0 bo'lsa va oyning ortiqchasi faqat ishlatilgan qism bo'lsa — naqd rad etiladi
  -- (bu yerda tekshirilmaydi: TZG da kelmagan dars qolmadi)

  -- Eski qo'lda tuzatishli oyda — "tekshirdim" belgisisiz saqlanmaydi
  select id into v_e from enrollments where student_id = 'TZD' and group_id = 'TZ1';
  perform tuzatish_qosh(v_e, '2026-09', 10000, 'eski qo''lda');
  select l.id into v_l from lessons l join _tz k on k.sana = l.sana where l.group_id = 'TZ1' and k.i = 9;
  begin
    perform tuzatish_darslar_qosh(v_e, '2026-09', array[v_l]);
    raise exception 'XATO: 0147 — qo''lda tuzatishli oyda ogohlantirishsiz saqlandi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  if jsonb_array_length(tuzatish_oyna(v_e, '2026-09') -> 'qolda') <> 1 then
    raise exception 'XATO: 0147 — oynada qo''lda tuzatish ko''rinmadi';
  end if;

  -- Qulflangan oy: o'quvchiga darhol, ustoz qismi kutiladi → keyingi oylikdan
  insert into maosh_oylar (davr) values ('2026-09') on conflict do nothing;
  v_r := tuzatish_darslar_qosh(v_e, '2026-09', array[v_l], null, 'keyingi_oy', true);
  if not (v_r ->> 'kutilmoqda')::boolean
     or (select maosh_holati from tuzatishlar where id = (v_r ->> 'id')::bigint) <> 'kutilmoqda' then
    raise exception 'XATO: 0147 — qulflangan oyda kutilmoqda emas';
  end if;
  if not exists (select 1 from bildirishnomalar where manba = 'tuzatish_qulf') then
    raise exception 'XATO: 0147 — rahbariyatga bildirishnoma ketmadi';
  end if;
  if (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZD') <> 650000 then
    raise exception 'XATO: 0147 — qulflangan oy oyligi o''zgardi';
  end if;
  v_t := tuzatish_maosh_qaror((v_r ->> 'id')::bigint, 'keyingi_oy');
  if v_t <> 1
     or not exists (select 1 from maosh_harakatlar where teacher_id = 'U02' and davr = '2026-10'
                    and turi = 'oquvchi_tuzatish' and summa = 50000 and not bekor) then
    raise exception 'XATO: 0147 — keyingi oylikdan ayirma yozilmadi: soni %, %', v_t,
      (select jsonb_agg(to_jsonb(m)) from maosh_harakatlar m where m.turi = 'oquvchi_tuzatish');
  end if;

  -- Ustoz tomonida ham round: stavka 250 000 / 13 = 19 230,77 → 19 231 (TZA, 1 tuzatilgan dars)
  update teacher_salaries set qiymati = 250000 where teacher_id = 'U02';
  if (select summa from maosh_ayirmalar('2026-09', 'U02') a where a.student_id = 'TZA' and a.sabab = 'tuzatish') <> 19231
     or (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZA') <> 250000 - 19231 then
    raise exception 'XATO: 0147 — ustoz yaxlitlashi: ayirma %, ulush %',
      (select summa from maosh_ayirmalar('2026-09', 'U02') a where a.student_id = 'TZA' and a.sabab = 'tuzatish'),
      (select summa from maosh_qatorlari('2026-09') where group_id = 'TZ1' and student_id = 'TZA');
  end if;
  update teacher_salaries set qiymati = 650000 where teacher_id = 'U02';

  -- Boshqa guruhlardagi eski tuzatishlar o'zgarmadi
  if (select coalesce(sum(tuzatish), 0) from invoices where enrollment_id not in
      (select id from enrollments where group_id = 'TZ1')) <> v_inv then
    raise exception 'XATO: 0147 — eski tuzatishlar summasi o''zgardi';
  end if;
  raise notice 'OK: 0147 — 42 308 × 2 = 84 616, naqd faqat ortiqcha (22 308), ikki marta yo''q, keldi/belgilanmagan yopiq, 600 000, ketma-ket ustma-ust emas, bekor, qolda ogohlantirish, qulf → keyingi oy';
end $$;

-- ============================================================
--  0148 — qayta hisob matnlari (faqat matn, mantiq o'zgarmagan)
-- ============================================================
\echo '--- 0148: qayta hisob matnlari ---'
do $$
declare f text;
begin
  if not exists (select 1 from bildirishnomalar where manba = 'tuzatish_qulf' and sarlavha like '%qayta hisoblandi%') then
    raise exception 'XATO: 0148 — qulf bildirishnomasi eski matnda';
  end if;
  if not exists (select 1 from maosh_harakatlar where turi = 'oquvchi_tuzatish' and izoh like 'Sentabr qayta hisobi:%') then
    raise exception 'XATO: 0148 — ustoz panelidagi izoh eski matnda: %',
      (select string_agg(izoh, ' | ') from maosh_harakatlar where turi = 'oquvchi_tuzatish');
  end if;
  foreach f in array array['tuzatish_darslar_qosh(uuid, text, uuid[], text, text, boolean)', 'tuzatish_oyna(uuid, text)',
                           'tuzatish_bekor(bigint, text)', 'tuzatish_maosh_qaror(bigint, text)',
                           'tuzatish_qosh(uuid, text, numeric, text)', 'tuzatish_tahrir(bigint, numeric, text)', 'tuzatish_ochirilmaydi()'] loop
    -- foydalanuvchiga ko'rinadigan eski matnlar qolmasin (izoh qatorlari hisobga olinmaydi)
    if pg_get_functiondef(f::regprocedure) ~ '(''Tuzatish|tuzatish berildi|'' tuzatishi: ''|qo''''lda tuzatish bor|— tuzatish #|Bu tuzatish bo''''yicha)' then
      raise exception 'XATO: 0148 — % da eski "tuzatish" matni qoldi', f;
    end if;
  end loop;
  raise notice 'OK: 0148 — bildirishnoma, ustoz izohi va xato xabarlari "qayta hisob"';
end $$;

-- ============================================================
--  0149 — muzlatish
-- ============================================================
\echo '--- 0149: muzlatish ---'
reset role;
reset request.jwt.claim.sub;
insert into groups (id, nom, subject_id, teacher_id, boshlanish, tugash, kun_turi, oylik_narx) values
  ('MZ1', 'Muzlatish test', 'ingliz-tili', 'U02', '15:00', '16:30', 'toq', 650000);
insert into students (id, fish, qoshilgan_sana) values ('MZA', 'Muz Bir', '2026-09-01');
create temp table _mz as
  select row_number() over (order by k) as i, k::date as sana
  from generate_series('2026-09-01'::date, '2026-09-30', '1 day') k, groups g
  where g.id = 'MZ1' and guruh_dars_kunimi(g.kunlar, k::date);
delete from _mz where i > 13;
insert into lessons (group_id, sana, otkazildi) select 'MZ1', sana, true from _mz where i <= 8;
insert into enrollments (student_id, group_id, boshlandi) values ('MZA', 'MZ1', '2026-09-01');
-- 1–4 keldi, 5–8 belgilanmagan
insert into attendance (lesson_id, student_id, holat)
  select l.id, 'MZA', 'keldi' from _mz k join lessons l on l.group_id = 'MZ1' and l.sana = k.sana where k.i <= 4;
insert into invoices (enrollment_id, davr, summa)
  select e.id, '2026-09', 550000 from enrollments e where e.group_id = 'MZ1';

do $$
declare
  v_e   uuid;
  v_id  bigint;
  v_d5  date := (select sana from _mz where i = 5);
  v_d8  date := (select sana from _mz where i = 8);
  v_d10 date := (select sana from _mz where i = 10);
  v_l   uuid;
  v_ok  boolean;
begin
  select id into v_e from enrollments where student_id = 'MZA' and group_id = 'MZ1';
  insert into payments (student_id, enrollment_id, sana, davr, summa, usul)
  values ('MZA', v_e, '2026-09-01', '2026-09', 550000, 'naqd');

  -- Kelgan kuni bor oraliq — rad
  v_ok := false;
  begin
    perform muzlatish_qosh(v_e, (select sana from _mz where i = 3), v_d8, 'Kasallik');
  exception when others then v_ok := sqlerrm like '%darsga kelgan%';
  end;
  if not v_ok then raise exception 'XATO: 0149 — kelgan kunni muzlatib bo''ldi'; end if;

  -- 5–10 dars kunlari muzlatiladi (5–8 o'tilgan, 9–10 hali ochilmagan)
  v_id := muzlatish_qosh(v_e, v_d5, v_d10, 'Kasallik', 'shifoxonada');

  if (select count(*) from attendance a join lessons l on l.id = a.lesson_id
      where l.group_id = 'MZ1' and a.student_id = 'MZA' and a.holat = 'kelmadi') <> 4 then
    raise exception 'XATO: 0149 — o''tgan 4 darsga "kelmadi" qo''yilmadi';
  end if;

  -- Yangi ochilgan dars (9) — "kelmadi" o'zi
  insert into lessons (group_id, sana, otkazildi) values ('MZ1', (select sana from _mz where i = 9), true) returning id into v_l;
  if (select holat from attendance where lesson_id = v_l and student_id = 'MZA') is distinct from 'kelmadi' then
    raise exception 'XATO: 0149 — yangi darsda muzlatilganga "kelmadi" qo''yilmadi';
  end if;
  -- Ustoz "keldi" qo'ysa ham "kelmadi" qoladi
  update attendance set holat = 'keldi' where lesson_id = v_l and student_id = 'MZA';
  if (select holat from attendance where lesson_id = v_l and student_id = 'MZA') <> 'kelmadi' then
    raise exception 'XATO: 0149 — muzlatilgan kunga "keldi" qo''yildi';
  end if;

  -- Qayta hisob: sentabr tugagan → bitta tuzatish. Muzlatish qo'shilganda 5–8 (4 dars) hisoblangan,
  -- 9-dars keyin qo'shildi → cron uni ham oladi (ikkinchi qator).
  -- n = tuzatish_oy_darslari: oy tugagan → o'tilgan darslar (8, keyin 9)
  if (select count(*) from tuzatishlar t where t.enrollment_id = v_e and not t.bekor and t.sabab like '%Muzlatish #%') <> 1 then
    raise exception 'XATO: 0149 — muzlatish qo''shilganda qayta hisob bo''lmadi';
  end if;
  if (select count(*) from tuzatish_darslar where enrollment_id = v_e and not bekor) <> 4 then
    raise exception 'XATO: 0149 — qayta hisobda 4 dars bo''lishi kerak';
  end if;
  if (select summa from invoices where enrollment_id = v_e and davr = '2026-09') <> 550000 - round(550000.0 / 8) * 4 then
    raise exception 'XATO: 0149 — hisob % (kutilgan %)',
      (select summa from invoices where enrollment_id = v_e and davr = '2026-09'), 550000 - round(550000.0 / 8) * 4;
  end if;
  perform muzlatish_qayta_hisob(null);
  if (select count(*) from tuzatish_darslar where enrollment_id = v_e and not bekor) <> 5 then
    raise exception 'XATO: 0149 — cron keyin ochilgan darsni qayta hisoblamadi';
  end if;
  -- Ikkinchi marta — takror yo'q
  perform muzlatish_qayta_hisob(null);
  if (select count(*) from tuzatish_darslar where enrollment_id = v_e and not bekor) <> 5 then
    raise exception 'XATO: 0149 — qayta hisob takrorlandi';
  end if;

  -- Ustma-ust muzlatish — rad
  v_ok := false;
  begin
    perform muzlatish_qosh(v_e, v_d8, v_d10 + 5, 'Safar');
  exception when others then v_ok := sqlerrm like '%allaqachon muzlatish%';
  end;
  if not v_ok then raise exception 'XATO: 0149 — ustma-ust muzlatish o''tdi'; end if;

  if not muzlatilgan_kun('MZ1', 'MZA', v_d8) or muzlatilgan_kun('MZ1', 'MZA', v_d5 - 1) then
    raise exception 'XATO: 0149 — muzlatilgan_kun noto''g''ri';
  end if;

  -- Muddatidan oldin tugatish va bekor
  perform muzlatish_tugat(v_id, v_d8);
  if (select gacha from muzlatishlar where id = v_id) <> v_d8 - 1 then
    raise exception 'XATO: 0149 — muzlatish_tugat gacha ni o''zgartirmadi';
  end if;
  perform muzlatish_bekor(v_id, 'sinov');
  if muzlatilgan_kun('MZ1', 'MZA', v_d5) then
    raise exception 'XATO: 0149 — bekor qilingan muzlatish hali ishlayapti';
  end if;

  if pg_get_functiondef('nazorat_yig()'::regprocedure) not like '%0149: muzlatish%'
     or pg_get_functiondef('oquvchi_reyting_hisobla(bigint)'::regprocedure) not like '%0149: muzlatish%' then
    raise exception 'XATO: 0149 — nazorat yoki reyting yangilanmadi';
  end if;
  raise notice 'OK: 0149 — kelgan kun rad, o''tgan/yangi darsga "kelmadi", keldi qo''yilmaydi, qayta hisob (4 → 5, takrorsiz), ustma-ust rad, tugatish, bekor, nazorat/reyting';
end $$;

\echo '--- 0157: xonalar — bir xonada bir vaqtda bitta faol guruh ---'
reset role;
reset request.jwt.claim.sub;
insert into groups (id, nom, teacher_id, boshlanish, tugash, oylik_narx, kunlar)
values ('XA1', 'Xona A', 'U01', '10:00', '11:30', 650000, '{1,3,5}'),
       ('XA2', 'Xona B', 'U02', '11:00', '12:15', 650000, '{1,3,5}'),
       ('XA3', 'Xona C', 'U02', '11:30', '13:00', 650000, '{1,3,5}'),
       ('XA4', 'Xona D', 'U02', '10:00', '11:30', 650000, '{2,4,6}');
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_x bigint := (select id from xonalar where raqam = 1); v_ok boolean;
begin
  if (select count(*) from xonalar) <> 4 or (select sigim from xonalar where nom = 'Los Vegas') <> 8 then
    raise exception 'XATO: 0157 — 4 ta xona yoki sig''im noto''g''ri';
  end if;
  update groups set xona_id = v_x where id = 'XA1';
  -- Ustma-ust (Du/Ch/Ju 11:00–11:30) — rad
  v_ok := false;
  begin update groups set xona_id = v_x where id = 'XA2';
  exception when others then v_ok := sqlerrm like '%band%Xona A%'; end;
  if not v_ok then raise exception 'XATO: 0157 — bir xonaga ustma-ust guruh qo''yildi'; end if;
  if xona_band_guruh(v_x, '{1}', '11:00', '12:15', 'XA2') is null then
    raise exception 'XATO: 0157 — xona_band_guruh to''qnashuvni ko''rmadi';
  end if;
  -- Ketma-ket (11:30 da tugaydi, 11:30 da boshlanadi) — mumkin
  update groups set xona_id = v_x where id = 'XA3';
  -- Boshqa kunlar (Se/Pa/Sh) shu vaqtda — mumkin
  update groups set xona_id = v_x where id = 'XA4';
  -- Vaqtni o'zgartirib to'qnashtirish ham rad
  v_ok := false;
  begin update groups set boshlanish = '11:00' where id = 'XA3';
  exception when others then v_ok := sqlerrm like '%band%'; end;
  if not v_ok then raise exception 'XATO: 0157 — vaqt o''zgarib to''qnashuv o''tdi'; end if;
  -- Yopilgan guruh xonani band qilmaydi
  update groups set holat = 'yopilgan' where id = 'XA1';
  update groups set tugash = '11:30', xona_id = v_x where id = 'XA2';   -- faqat yopilgan XA1 bilan kesishadi
  -- Yopilganni qayta ochish — endi u to'qnashadi, rad
  v_ok := false;
  begin update groups set holat = 'faol' where id = 'XA1';
  exception when others then v_ok := sqlerrm like '%band%'; end;
  if not v_ok then raise exception 'XATO: 0157 — qayta ochilgan guruh band xonaga tushdi'; end if;
  update xonalar set sigim = 11 where raqam = 1;
  raise notice 'OK: 0157 — xona to''qnashuvi rad, ketma-ket va boshqa kun mumkin, yopilgan band qilmaydi';
end $$;

set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
declare v_n int;
begin
  if (select count(*) from xonalar) <> 4 then raise exception 'XATO: 0157 — qabulxona xonalarni ko''rmaydi'; end if;
  begin
    insert into xonalar (raqam, nom, sigim) values (9, 'Yashirin', 5);
    raise exception 'XATO: 0157 — qabulxona xona qo''shdi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  update xonalar set sigim = 99 where raqam = 1;
  get diagnostics v_n = row_count;
  if v_n <> 0 then raise exception 'XATO: 0157 — qabulxona xona sig''imini o''zgartirdi'; end if;
  raise notice 'OK: 0157 — qabulxona xonani ko''radi, o''zgartira olmaydi';
end $$;

set request.jwt.claim.sub = '44444444-4444-4444-4444-444444444444';   -- o'quvchi
do $$
begin
  if (select count(*) from xonalar) <> 4 then raise exception 'XATO: 0157 — o''quvchi xona nomini ko''rmaydi'; end if;
  raise notice 'OK: 0157 — o''quvchi xonalarni ko''radi';
end $$;
reset role;
reset request.jwt.claim.sub;
delete from groups where id in ('XA1', 'XA2', 'XA3', 'XA4');


\echo '--- 0159: kitoblar — qo''lda sanoq (ombordagi haqiqiy son) ---'
reset role;
reset request.jwt.claim.sub;
insert into kitoblar (id, nom) values ('00000000-0000-0000-0000-00000000b159', 'Sanoq kitobi');
insert into kitob_kirim (kitob_id, soni) values ('00000000-0000-0000-0000-00000000b159', 10);
set role authenticated;
set request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';   -- admin
do $$
declare v_k uuid := '00000000-0000-0000-0000-00000000b159'; v_f int; v_q record; v_ok boolean;
begin
  v_f := kitob_sanoq(v_k, 7, 'hisobsiz berilgan');
  if v_f <> -3 then raise exception 'XATO: 0159 - farq % (kutilgan -3)', v_f; end if;
  select * into v_q from kitob_qoldiq() where kitob_id = v_k;
  if v_q.omborda <> 7 or v_q.bosh <> 7 or v_q.tuzatish <> -3 or v_q.kelgan <> 10 then
    raise exception 'XATO: 0159 - qoldiq noto''g''ri: omborda %, bo''sh %, tuzatish %', v_q.omborda, v_q.bosh, v_q.tuzatish;
  end if;
  -- O'zgarishsiz sanoq rad
  v_ok := false;
  begin perform kitob_sanoq(v_k, 7, 'yana sanadim');
  exception when others then v_ok := sqlerrm like '%o''zgarish yo''q%'; end;
  if not v_ok then raise exception 'XATO: 0159 - o''zgarishsiz sanoq yozildi'; end if;
  -- Sababsiz rad
  v_ok := false;
  begin perform kitob_sanoq(v_k, 5, ' ');
  exception when others then v_ok := sqlerrm like '%Sababini%'; end;
  if not v_ok then raise exception 'XATO: 0159 - sababsiz sanoq yozildi'; end if;
  -- Ko'payish ham mumkin
  if kitob_sanoq(v_k, 9, 'ortiqcha chiqdi') <> 2 then raise exception 'XATO: 0159 - +2 yozilmadi'; end if;
  if (select omborda from kitob_qoldiq() where kitob_id = v_k) <> 9 then raise exception 'XATO: 0159 - omborda 9 emas'; end if;
  -- Kirimni kamaytirish tuzatishni hisobga oladi: 10 -> 2 bo'lsa omborda 1 qoladi (manfiy emas) — mumkin;
  -- 10 -> 0 ga tushirib bo'lmaydi (soni >= 1), lekin bo'sh qoldiq manfiyga ketmasin: sanoq 0 qilib, keyin kirimni kamaytirish rad
  perform kitob_sanoq(v_k, 0, 'hammasi tarqatilgan');
  v_ok := false;
  begin perform kitob_kirim_tahrir((select id from kitob_kirim where kitob_id = v_k), 5, null, null);
  exception when others then v_ok := sqlerrm like '%yetmay%'; end;
  if not v_ok then raise exception 'XATO: 0159 - kirimni kamaytirish tuzatishdan keyin manfiy qoldiq berdi'; end if;
  if (select count(*) from kitob_tuzatish where kitob_id = v_k) <> 3 then raise exception 'XATO: 0159 - tarixda 3 ta yozuv emas'; end if;
  raise notice 'OK: 0159 - sanoq farqni yozadi (−/+), qoldiqqa kiradi, o''zgarishsiz/sababsiz rad, kirim tahriri hisobga oladi';
end $$;

set request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';   -- qabulxona
do $$
declare v_ok boolean := false;
begin
  begin perform kitob_sanoq('00000000-0000-0000-0000-00000000b159', 4, 'urinish');
  exception when others then v_ok := sqlerrm like '%direktor, admin yoki manager%'; end;
  if not v_ok then raise exception 'XATO: 0159 - qabulxona qoldiqni tuzatdi'; end if;
  if (select count(*) from kitob_tuzatish) <> 0 then raise exception 'XATO: 0159 - qabulxona tuzatish tarixini ko''rdi'; end if;
  begin
    insert into kitob_tuzatish (kitob_id, farq, oldin, keyin, sabab) values ('00000000-0000-0000-0000-00000000b159', 5, 0, 5, 'to''g''ridan');
    raise exception 'XATO: 0159 - jadvalga to''g''ridan yozildi';
  exception when others then if sqlerrm like 'XATO%' then raise; end if;
  end;
  raise notice 'OK: 0159 - qabulxona sanoq qila olmaydi va tarixni ko''rmaydi';
end $$;
reset role;
reset request.jwt.claim.sub;
