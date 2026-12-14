# -*- coding: utf-8 -*-
"""
WBA — Face ID ko'prigi (0151).

Hikvision terminalidan (markaz Wi-Fi'da) xodimlarning o'tishlarini O'QIYDI va
wbalc.uz bazasiga (faceid_yoz) yuboradi. Windows 7 + Python 3.8 uchun.

Qoidalar:
  * Terminalga hech narsa YOZILMAYDI: sozlamalar, ISUP (ENWIN), o'quvchilar —
    hammasi o'z holicha. Faqat ikkita o'qish so'rovi: hodisalar jurnali va
    xodimlar ro'yxati (WBAX bilan boshlanganlar).
  * Faqat WBAX001..WBAX999 raqamli o'tishlar yuboriladi. O'quvchilar yuborilmaydi.
  * Saytga service_role emas, anon kalit + faceid_sir: bu bilan faqat hodisa
    qo'shish mumkin.
  * Terminal paroli birinchi ishga tushganda Windows DPAPI bilan shifrlanib
    parol.dat ga yoziladi va sozlamalar.ini dan o'chiriladi.

Ishga tushirish: OQING.md
"""
import base64
import configparser
import ctypes
import ctypes.wintypes
import datetime as dt
import json
import logging
import logging.handlers
import os
import sys
import time
import uuid
import xml.etree.ElementTree as ET

try:
    import requests
    from requests.auth import HTTPDigestAuth
except ImportError:  # pragma: no cover
    print("requests o'rnatilmagan. Buyruq: py -3.8 -m pip install requests")
    sys.exit(1)

VERSIYA = "1.1"
PAPKA = os.path.dirname(os.path.abspath(__file__))
SOZLAMA = os.path.join(PAPKA, "sozlamalar.ini")
PAROL_FAYL = os.path.join(PAPKA, "parol.dat")
HOLAT_FAYL = os.path.join(PAPKA, "holat.json")
JURNAL = os.path.join(PAPKA, "faceid.log")

KOD_BOSH = "WBAX"
TOSHKENT = dt.timezone(dt.timedelta(hours=5))
# Muvaffaqiyatli o'tish: 1 — karta, 38 — barmoq izi, 75 — yuz (Hikvision minor kodlari)
OTISH_MINOR = {1, 38, 75}
SIKL_SONIYA = 60
XODIM_TEKSHIRUV_SONIYA = 600
OVERLAP = dt.timedelta(minutes=3)
BOSHLANG_ICH_ORQAGA = dt.timedelta(days=2)

log = logging.getLogger("faceid")


# ------------------------------------------------------------------
#  Windows DPAPI — parolni shu Windows foydalanuvchisiga bog'lab shifrlash
# ------------------------------------------------------------------
class _BLOB(ctypes.Structure):
    _fields_ = [("cbData", ctypes.wintypes.DWORD), ("pbData", ctypes.POINTER(ctypes.c_char))]


def _blob(b):
    buf = ctypes.create_string_buffer(b, len(b))
    return _BLOB(len(b), ctypes.cast(buf, ctypes.POINTER(ctypes.c_char))), buf


def _dpapi(data, shifrla):
    inp, _buf = _blob(data)
    out = _BLOB()
    fn = ctypes.windll.crypt32.CryptProtectData if shifrla else ctypes.windll.crypt32.CryptUnprotectData
    if not fn(ctypes.byref(inp), None, None, None, None, 0, ctypes.byref(out)):
        raise OSError("DPAPI xatosi")
    try:
        return ctypes.string_at(out.pbData, out.cbData)
    finally:
        ctypes.windll.kernel32.LocalFree(out.pbData)


def parol_ol(cfg):
    """sozlamalar.ini da parol bo'lsa — shifrlab parol.dat ga o'tkazadi va ini dan o'chiradi."""
    ochiq = cfg.get("terminal", "parol", fallback="").strip()
    if ochiq:
        if os.name == "nt":
            with open(PAROL_FAYL, "wb") as f:
                f.write(base64.b64encode(_dpapi(ochiq.encode("utf-8"), True)))
            cfg.set("terminal", "parol", "")
            with open(SOZLAMA, "w", encoding="utf-8") as f:
                cfg.write(f)
            log.info("Terminal paroli shifrlandi (parol.dat), sozlamalar.ini dan o'chirildi.")
        return ochiq
    if os.path.exists(PAROL_FAYL):
        with open(PAROL_FAYL, "rb") as f:
            return _dpapi(base64.b64decode(f.read()), False).decode("utf-8")
    raise SystemExit("Terminal paroli yo'q: sozlamalar.ini dagi [terminal] parol = ... ni to'ldiring.")


# ------------------------------------------------------------------
#  Holat (oxirgi o'qilgan vaqt) — kompyuter o'chib yonsa ham davom etadi
# ------------------------------------------------------------------
def holat_oqi():
    try:
        with open(HOLAT_FAYL, "r", encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def holat_yoz(h):
    vaqtincha = HOLAT_FAYL + ".tmp"
    with open(vaqtincha, "w", encoding="utf-8") as f:
        json.dump(h, f, ensure_ascii=False)
    os.replace(vaqtincha, HOLAT_FAYL)


def iso(d):
    return d.astimezone(TOSHKENT).replace(microsecond=0).isoformat()


def vaqt_oqi(s):
    # "2026-12-14T09:01:02+05:00"; ba'zi proshivkalar zonasiz beradi — Toshkent deb olamiz
    d = dt.datetime.fromisoformat(s.replace("Z", "+00:00"))
    return d if d.tzinfo else d.replace(tzinfo=TOSHKENT)


# ------------------------------------------------------------------
#  Terminal (ISAPI) — faqat o'qish
# ------------------------------------------------------------------
class _DigestSorovsiz(HTTPDigestAuth):
    """Ba'zi Hikvision proshivkalari digest 'uri' ichida ?format=json ni qabul qilmaydi."""
    def build_digest_header(self, method, url):
        return super().build_digest_header(method, url.split("?", 1)[0])


class Terminal:
    """Har so'rovga yangi digest (eski nonce qayta ishlatilmaydi). 401 bo'lsa — uri'siz variant."""

    def __init__(self, manzil, foydalanuvchi, parol):
        self.asos = "http://%s" % manzil.strip().rstrip("/")
        self.foyd, self.parol = foydalanuvchi, parol
        self.sorovsiz = False  # 401 dan keyin topilgan variant eslab qolinadi
        self.s = requests.Session()

    def _auth(self, sorovsiz):
        return (_DigestSorovsiz if sorovsiz else HTTPDigestAuth)(self.foyd, self.parol)

    def _so(self, method, yol, **kw):
        url = self.asos + yol
        r = self.s.request(method, url, auth=self._auth(self.sorovsiz), timeout=kw.pop("timeout", 20), **kw)
        if r.status_code == 401 and "?" in yol:
            r2 = self.s.request(method, url, auth=self._auth(not self.sorovsiz), timeout=20, **kw)
            if r2.status_code != 401:
                self.sorovsiz = not self.sorovsiz
                log.info("Terminal digest varianti: %s", "uri so'rovsiz" if self.sorovsiz else "oddiy")
                r = r2
        if r.status_code == 401:
            log.warning("401: %s | %s", r.headers.get("WWW-Authenticate", "-")[:160], r.text[:300].replace("\n", " "))
        r.raise_for_status()
        return r

    def seriya(self):
        r = self._so("GET", "/ISAPI/System/deviceInfo", timeout=10)
        root = ET.fromstring(r.content)
        for el in root.iter():
            if el.tag.split("}")[-1] == "serialNumber" and el.text:
                return "".join(ch for ch in el.text.strip() if ch.isalnum() or ch in "-_")[-64:]
        raise ValueError("deviceInfo da serialNumber yo'q")

    def hodisalar(self, dan, gacha):
        """major=5 (hodisa) bo'yicha jurnal, sahifalab. Faqat WBAX va muvaffaqiyatli o'tishlar."""
        qidiruv = str(uuid.uuid4())
        pos, natija = 0, []
        while True:
            tana = {"AcsEventCond": {
                "searchID": qidiruv, "searchResultPosition": pos, "maxResults": 30,
                "major": 5, "minor": 0, "startTime": iso(dan), "endTime": iso(gacha),
            }}
            r = self._so("POST", "/ISAPI/AccessControl/AcsEvent?format=json", json=tana)
            ac = r.json().get("AcsEvent", {})
            royxat = ac.get("InfoList") or []
            for h in royxat:
                kod = str(h.get("employeeNoString") or h.get("employeeNo") or "").strip().upper()
                if not kod.startswith(KOD_BOSH) or len(kod) != 7 or not kod[4:].isdigit():
                    continue
                if int(h.get("minor") or 0) not in OTISH_MINOR:
                    continue
                try:
                    natija.append({"serial_no": int(h["serialNo"]), "kod": kod, "vaqt": iso(vaqt_oqi(h["time"]))})
                except (KeyError, ValueError):
                    log.warning("Tushunarsiz yozuv o'tkazib yuborildi: %s", {k: h.get(k) for k in ("serialNo", "time", "minor")})
            pos += len(royxat)
            if ac.get("responseStatusStrg") != "MORE" or not royxat:
                return natija

    def bor_xodimlar(self, kodlar):
        """Berilgan WBAX raqamlardan qaysilari terminalda bor."""
        bor = set()
        for i in range(0, len(kodlar), 30):
            bolak = kodlar[i:i + 30]
            tana = {"UserInfoSearchCond": {
                "searchID": str(uuid.uuid4()), "searchResultPosition": 0, "maxResults": 30,
                "EmployeeNoList": [{"employeeNo": k} for k in bolak],
            }}
            r = self._so("POST", "/ISAPI/AccessControl/UserInfo/Search?format=json", json=tana)
            for u in (r.json().get("UserInfoSearch", {}).get("UserInfo") or []):
                bor.add(str(u.get("employeeNo", "")).upper())
        return bor


# ------------------------------------------------------------------
#  Sayt (Supabase RPC)
# ------------------------------------------------------------------
class Sayt:
    def __init__(self, url, anon, sir):
        self.url = url.strip().rstrip("/")
        self.sir = sir.strip()
        self.s = requests.Session()
        self.s.headers.update({"apikey": anon.strip(), "Authorization": "Bearer " + anon.strip(),
                               "Content-Type": "application/json"})

    def _rpc(self, nom, tana):
        r = self.s.post("%s/rest/v1/rpc/%s" % (self.url, nom), data=json.dumps(tana), timeout=30)
        if r.status_code >= 400:
            raise RuntimeError("%s: %s %s" % (nom, r.status_code, r.text[:300]))
        return r.json()

    def yoz(self, qurilma, hodisalar, holat):
        return self._rpc("faceid_yoz", {"p_sir": self.sir, "p_qurilma": qurilma,
                                        "p_hodisalar": hodisalar, "p_holat": holat})

    def kodlar(self):
        return self._rpc("faceid_kodlar", {"p_sir": self.sir}) or []


# ------------------------------------------------------------------
#  Asosiy sikl
# ------------------------------------------------------------------
def sikl(cfg):
    term = Terminal(cfg.get("terminal", "manzil"), cfg.get("terminal", "foydalanuvchi", fallback="admin"), parol_ol(cfg))
    sayt = Sayt(cfg.get("sayt", "supabase_url"), cfg.get("sayt", "anon_kalit"), cfg.get("sayt", "faceid_sir"))
    h = holat_oqi()
    qurilma = h.get("qurilma") or cfg.get("terminal", "nom", fallback="WBA-TERMINAL")
    oxirgi_tekshiruv, yoq = 0.0, []
    ketma_ket_401 = 0

    while True:
        holat = {"versiya": VERSIYA, "terminal": "ok"}
        hodisalar = []
        try:
            if not h.get("qurilma"):
                qurilma = h["qurilma"] = term.seriya()
                holat_yoz(h)
                log.info("Terminal topildi, seriya: %s", qurilma)
            hozir = dt.datetime.now(TOSHKENT)
            dan = vaqt_oqi(h["oxirgi"]) - OVERLAP if h.get("oxirgi") else hozir - BOSHLANG_ICH_ORQAGA
            hodisalar = term.hodisalar(dan, hozir + dt.timedelta(minutes=1))

            if time.time() - oxirgi_tekshiruv > XODIM_TEKSHIRUV_SONIYA:
                kerak = [k for k in sayt.kodlar() if isinstance(k, str)]
                bor = term.bor_xodimlar(kerak) if kerak else set()
                yoq = sorted(set(kerak) - bor)
                oxirgi_tekshiruv = time.time()
                if yoq:
                    log.warning("Terminalda yo'q xodimlar: %s", ", ".join(yoq))
        except requests.HTTPError as e:
            kod = e.response.status_code if e.response is not None else 0
            holat = {"versiya": VERSIYA, "terminal": "ruxsat_yoq" if kod in (401, 403) else "javob_yoq", "xato": "HTTP %s" % kod}
            log.warning("Terminal rad etdi: %s", e)
            if kod in (401, 403):
                ketma_ket_401 += 1
        except requests.RequestException as e:
            holat = {"versiya": VERSIYA, "terminal": "javob_yoq", "xato": type(e).__name__}
            log.warning("Terminal javob bermadi: %s", e)
        except Exception as e:  # noqa: BLE001 — dastur to'xtamasin
            holat = {"versiya": VERSIYA, "terminal": "xato", "xato": str(e)[:200]}
            log.exception("Terminalni o'qishda xato")
        holat["yoq_xodimlar"] = yoq

        try:
            yangi = 0
            for i in range(0, max(len(hodisalar), 1), 200):
                javob = sayt.yoz(qurilma, hodisalar[i:i + 200], holat)
                yangi += int(javob.get("yangi", 0))
            if hodisalar:
                h["oxirgi"] = max(x["vaqt"] for x in hodisalar)
            elif holat["terminal"] == "ok":
                # yangi o'tish yo'q — keyingi safar shu daqiqadan boshlab o'qiymiz
                h["oxirgi"] = iso(dt.datetime.now(TOSHKENT) - OVERLAP)
            holat_yoz(h)
            if yangi:
                log.info("%s ta yangi o'tish saytga yozildi.", yangi)
        except Exception as e:  # noqa: BLE001
            # Saytga yetmadi — "oxirgi" o'zgarmaydi, keyingi siklda qayta yuboriladi
            log.warning("Saytga yuborib bo'lmadi: %s", e)

        if holat["terminal"] == "ok":
            ketma_ket_401 = 0
        # Hikvision ko'p xato kirishdan keyin IP'ni bloklaydi — 3 marta 401 dan keyin 10 daqiqa kutamiz
        time.sleep(600 if ketma_ket_401 >= 3 else SIKL_SONIYA)


def main():
    h = logging.handlers.RotatingFileHandler(JURNAL, maxBytes=1_000_000, backupCount=3, encoding="utf-8")
    h.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(message)s"))
    log.addHandler(h)
    log.addHandler(logging.StreamHandler())
    log.setLevel(logging.INFO)

    if not os.path.exists(SOZLAMA):
        raise SystemExit("sozlamalar.ini topilmadi. sozlamalar.namuna.ini dan nusxa oling va to'ldiring.")
    cfg = configparser.ConfigParser()
    cfg.read(SOZLAMA, encoding="utf-8")
    if "--tekshir" in sys.argv:
        t = Terminal(cfg.get("terminal", "manzil"), cfg.get("terminal", "foydalanuvchi", fallback="admin"), parol_ol(cfg))
        for nom, fn in (("deviceInfo", t.seriya),
                        ("hodisalar (oxirgi 1 kun)", lambda: len(t.hodisalar(dt.datetime.now(TOSHKENT) - dt.timedelta(days=1), dt.datetime.now(TOSHKENT)))),
                        ("xodim qidirish", lambda: sorted(t.bor_xodimlar(["WBAX001"])))):
            try:
                log.info("OK  %s: %s", nom, fn())
            except Exception as e:  # noqa: BLE001
                log.info("XATO %s: %s", nom, e)
        return
    if len(cfg.get("sayt", "faceid_sir", fallback="")) < 32:
        raise SystemExit("sozlamalar.ini: faceid_sir kamida 32 belgi bo'lsin.")
    log.info("Face ID ko'prigi %s ishga tushdi.", VERSIYA)
    while True:
        try:
            sikl(cfg)
        except SystemExit:
            raise
        except Exception:  # noqa: BLE001
            log.exception("Kutilmagan xato — 60 soniyadan keyin qayta boshlanadi")
            time.sleep(60)


if __name__ == "__main__":
    main()
