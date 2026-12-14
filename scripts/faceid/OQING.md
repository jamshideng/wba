# Face ID ko'prigi — o'rnatish (Windows 7)

Terminal (Hikvision DS-K1T343MWX, `192.168.0.149`, routerga kabel bilan (Wi-Fi'da qurilmalar bir-birini ko'rmaydi)) → shu kompyuter →
wbalc.uz `/crm/xodim-davomati`. Terminalga hech narsa yozilmaydi; ENWIN (ISUP,
o'quvchilar) o'z holicha qoladi.

## 0. Bir marta, saytda (Jamshid)
1. `0151_faceid_xodim_davomat.sql` migratsiyasi prod'ga (Jamshid "ha" deganidan keyin).
2. Supabase → SQL Editor'da sir yaratiladi (kamida 32 belgi, tasodifiy):
   `select vault.create_secret('<tasodifiy-sir>', 'faceid_sir');`
3. `/crm/xodim-davomati` → "Terminal raqamlari": har xodimga WBAX001, WBAX002 …

## 1. Kompyuterga Python 3.8.10
- python.org/downloads/release/python-3810 → 64-bit: "Windows x86-64 executable installer",
  32-bit: "Windows x86 executable installer".
- O'rnatishda **Add Python 3.8 to PATH** belgisi.
- `cmd` → `py -3.8 --version` → `Python 3.8.10`
- `py -3.8 -m pip install requests`
- `ping 192.168.0.149` → `Ответ от 192.168.0.149: число байт=32`

## 2. Dastur
1. `faceid` papkasini `C:\WBA\faceid` ga ko'chiring (shu 4 fayl).
2. `sozlamalar.namuna.ini` → nusxasini `sozlamalar.ini` deb nomlang, to'ldiring:
   terminal paroli, supabase_url, anon_kalit, faceid_sir.
3. Sinov: `cmd` → `cd C:\WBA\faceid` → `py -3.8 faceid_koprik.py`
   - "Terminal topildi, seriya: …" chiqishi kerak.
   - Parol shifrlanib `parol.dat` ga o'tadi, `sozlamalar.ini` dan o'chadi.
   - Ctrl+C bilan to'xtating.
4. Avtomatik ishga tushish: `Win+R` → `shell:startup` → ochilgan papkaga
   `ishga_tushir.bat` ning **yorlig'ini** (ярлык) qo'ying.

## 3. Tekshirish
- Xodim terminaldan o'tadi → 1–2 daqiqada `/crm/xodim-davomati` da ko'rinadi.
- Jurnal: `C:\WBA\faceid\faceid.log`.
- Sahifada "Terminal bilan aloqa uzilgan" — kompyuter o'chiq yoki dastur ishlamayapti.
  Yozuvlar terminalda saqlanadi, dastur qayta ishga tushganda tushadi.

## Xodim qo'shish
1. Saytda: "Terminal raqamlari" → keyingi raqam (masalan WBAX011), ism, saytdagi xodim.
2. Terminalda: Shaxs → qo'shish → **Xodim raqami = WBAX011**, ism, yuz.
3. ENWIN sinxronlashda xodim o'chib ketsa, sahifada "Terminalda yo'q xodimlar" chiqadi —
   terminalda qayta kiriting.

## Xavfsizlik
- `sozlamalar.ini`, `parol.dat`, `holat.json`, `faceid.log` git'ga tushmaydi.
- `faceid_sir` bilan faqat WBAX hodisa qo'shish mumkin — o'qish, o'chirish yo'q.
  Sir sizib ketsa: Supabase Vault'da `faceid_sir` ni almashtiring va ini'ga yangisini yozing.
- IP o'zgarsa (router qayta yoqilganda): routerda terminal IP manzilini
  biriktirib qo'ying (hozir .149) (DHCP reservation) yoki ini'dagi `manzil` ni yangilang.
