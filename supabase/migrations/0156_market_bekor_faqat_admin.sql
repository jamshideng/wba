-- ============================================================
--  0156 — Woblar Market: buyurtmani FAQAT admin bekor qiladi (Jamshid, 17.12)
--
--  Avval (0040/0061/0116): o'quvchi va ota-ona olib ketilmagan
--  buyurtmani o'zi bekor qilib, woblarni qaytarib olardi; qabulxona ham
--  bekor qila olardi. Endi: buyurtma berilgach o'quvchi woblarni qaytarib
--  ololmaydi. Bekor qilish — faqat rahbariyat (app_is_admin: admin,
--  direktor, manager). Bekor qilinsa — woblar to'liq qaytadi, jarima yo'q,
--  mahsulot bo'shaydi (0155 qoidasi o'zgarmaydi).
--
--  Server chaqiruvi (auth.uid() is null — cron, ko'chirish) avvalgidek o'tadi.
-- ============================================================

create or replace function market_bekor(p_kod text, p_sabab text default null) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_b woblr_redemptions;
begin
  if auth.uid() is not null and not app_is_admin() then
    raise exception 'Buyurtmani faqat admin bekor qila oladi.';
  end if;

  select * into v_b from woblr_redemptions where kod = upper(trim(p_kod)) for update;
  if v_b.id is null or v_b.holat = 'bekor' then
    raise exception 'Kod topilmadi yoki buyurtma allaqachon bekor qilingan.';
  end if;

  update woblr_redemptions
     set holat = 'bekor', bekor_sabab = nullif(trim(p_sabab), ''), bekor_qildi = auth.uid()
   where id = v_b.id;

  update woblr_rewards
     set qolgan_soni = qolgan_soni + v_b.soni, updated_at = now()
   where id = v_b.reward_id and not cheksiz;
end;
$$;

comment on function market_bekor(text, text) is
  'Buyurtmani bekor qiladi: woblar va mahsulot qaytadi. Faqat rahbariyat (0156); o''quvchi, ota-ona, qabulxona — yo''q.';
