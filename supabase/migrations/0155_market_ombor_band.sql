-- ============================================================
--  0155 — Woblar Market: ombor soni BAND buyurtmalarni hisobga oladi
--  (Jamshid, 17.12)
--
--  Qoida: buyurtma berilgan zahoti woblar yechiladi va mahsulot o'sha
--  o'quvchiga BAND bo'ladi. Hali olib ketmagan bo'lsa ham, keyingi
--  o'quvchi uni ololmaydi. Bekor qilinsa (o'quvchi o'zi qilsa ham) —
--  woblar to'liq qaytadi, jarima yo'q, mahsulot yana bo'shaydi.
--
--  Bazada bu 0040 dan beri shunday: market_buyurtma qolgan_soni ni
--  darhol kamaytiradi. Xato admin formasida edi: "Omborda nechta"
--  maydoni qolgan_soni ni TO'G'RIDAN-TO'G'RI yozib qo'yardi. Admin
--  qo'lidagi haqiqiy sonni (olib ketilmaganlari bilan) yozsa — band
--  qilinganlar ikkinchi marta sotuvga chiqardi; birinchi o'quvchi kelganda
--  narsa qolmasdi. Eskirgan forma bilan saqlansa ham shunday bo'lardi.
--
--  Endi admin JAMI sonni kiritadi (markazdagi, olib ketilmaganlari bilan;
--  oldindan rejimda — jami nechta buyurtma olinadi). Bo'sh soni bazada,
--  mahsulot qatori qulf ostida hisoblanadi:
--      qolgan_soni = jami − band   (band = 'buyurtma' + 'kutilmoqda' donalari)
--  Jami band'dan kam bo'lsa — saqlanmaydi.
-- ============================================================

create or replace function market_ombor_belgila(p_reward uuid, p_jami int)
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_m    woblr_rewards;
  v_band int;
begin
  if auth.uid() is not null and not app_is_admin() then
    raise exception 'Omborni faqat admin yoki direktor belgilaydi.';
  end if;
  if p_jami is null or p_jami < 0 then
    raise exception 'Soni manfiy bo''lmaydi.';
  end if;

  -- market_buyurtma / market_bekor bilan navbat: avval mahsulot qatori qulflanadi
  select * into v_m from woblr_rewards where id = p_reward for update;
  if v_m.id is null then
    raise exception 'Mahsulot topilmadi.';
  end if;
  if v_m.cheksiz then
    return 0;
  end if;

  select coalesce(sum(soni), 0)::int into v_band
    from woblr_redemptions
   where reward_id = p_reward and holat in ('buyurtma', 'kutilmoqda');

  if p_jami < v_band then
    raise exception 'Jami % ta bo''lmaydi: % tasi buyurtma qilingan, hali olib ketilmagan. Kamaytirish uchun avval buyurtmani bering yoki bekor qiling.', p_jami, v_band;
  end if;

  update woblr_rewards set qolgan_soni = p_jami - v_band, updated_at = now() where id = p_reward;
  return p_jami - v_band;
end;
$$;

comment on function market_ombor_belgila(uuid, int) is
  'Admin jami sonni beradi; bo''sh soni (qolgan_soni) = jami − band (olib ketilmagan buyurtmalar). Qaytadi: bo''sh soni.';

revoke execute on function market_ombor_belgila(uuid, int) from public, anon;
grant  execute on function market_ombor_belgila(uuid, int) to authenticated;

comment on column woblr_rewards.qolgan_soni is
  'BO''SH dona: buyurtma qilinmagan. Buyurtmada kamayadi, bekorda qaytadi. Admin to''g''ridan yozmaydi — market_ombor_belgila(jami).';
