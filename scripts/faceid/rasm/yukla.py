# -*- coding: utf-8 -*-
"""
WBA — xodimlarni rasmlari bilan Hikvision terminaliga yuklash (bir martalik).

Faqat WBAX001..WBAX010 ga tegadi. ENWIN (o'quvchilar, ISUP) va boshqa
sozlamalarga tegmaydi. Hech narsa o'chirilmaydi. Terminalda allaqachon bor
va yuzi bor xodim o'tkazib yuboriladi.
"""
import getpass, json, os, sys, uuid
import requests
from requests.auth import HTTPDigestAuth

MANZIL = "http://192.168.0.149"
PAPKA = os.path.dirname(os.path.abspath(__file__))
XODIMLAR = [
    ("WBAX001", "Diana Axmedova"), ("WBAX002", "Sanobar Ergasheva"), ("WBAX003", "Komilaxon Bozorboyeva"),
    ("WBAX004", "Madina Berdiyeva"), ("WBAX005", "Luiza Xamdamova"), ("WBAX006", "Abu Tolib Eshpo'latov"),
    ("WBAX007", "Ozoda Nurillayeva"), ("WBAX008", "Axliddin A'zamov"), ("WBAX009", "Shoxjaxon Shuxratov"),
    ("WBAX010", "Muhammadamin"),
]


class _DigestSorovsiz(HTTPDigestAuth):
    def build_digest_header(self, method, url):
        return super().build_digest_header(method, url.split("?", 1)[0])


class Terminal:
    def __init__(self, foyd, parol):
        self.foyd, self.parol, self.sorovsiz = foyd, parol, False
        self.s = requests.Session()

    def so(self, method, yol, **kw):
        url = MANZIL + yol
        auth = (_DigestSorovsiz if self.sorovsiz else HTTPDigestAuth)(self.foyd, self.parol)
        r = self.s.request(method, url, auth=auth, timeout=30, **kw)
        if r.status_code == 401 and "?" in yol:
            auth2 = (HTTPDigestAuth if self.sorovsiz else _DigestSorovsiz)(self.foyd, self.parol)
            r2 = self.s.request(method, url, auth=auth2, timeout=30, **kw)
            if r2.status_code != 401:
                self.sorovsiz, r = not self.sorovsiz, r2
        return r

    def xodim(self, kod):
        tana = {"UserInfoSearchCond": {"searchID": str(uuid.uuid4()), "searchResultPosition": 0, "maxResults": 5,
                                       "EmployeeNoList": [{"employeeNo": kod}]}}
        r = self.so("POST", "/ISAPI/AccessControl/UserInfo/Search?format=json", json=tana)
        r.raise_for_status()
        for u in (r.json().get("UserInfoSearch", {}).get("UserInfo") or []):
            if str(u.get("employeeNo", "")).upper() == kod:
                return u
        return None

    def xodim_qosh(self, kod, ism):
        tana = {"UserInfo": {"employeeNo": kod, "name": ism, "userType": "normal",
                             "Valid": {"enable": True, "beginTime": "2026-01-01T00:00:00",
                                       "endTime": "2037-12-31T23:59:59", "timeType": "local"},
                             "doorRight": "1", "RightPlan": [{"doorNo": 1, "planTemplateNo": "1"}]}}
        return self.so("POST", "/ISAPI/AccessControl/UserInfo/Record?format=json", json=tana)

    def yuz_qosh(self, kod, rasm):
        malumot = json.dumps({"faceLibType": "blackFD", "FDID": "1", "FPID": kod})
        with open(rasm, "rb") as f:
            img = f.read()
        fayllar = {"FaceDataRecord": (None, malumot, "application/json"),
                   "img": (os.path.basename(rasm), img, "image/jpeg")}
        r = self.so("POST", "/ISAPI/Intelligent/FDLib/FaceDataRecord?format=json", files=fayllar)
        if r.status_code >= 400 or (r.headers.get("Content-Type", "").startswith("application/json") and r.json().get("statusCode", 1) != 1):
            # yuz allaqachon bo'lsa yoki proshivka boshqacha bo'lsa — FDSetUp (yangilash)
            r2 = self.so("PUT", "/ISAPI/Intelligent/FDLib/FDSetUp?format=json", files=fayllar)
            if r2.status_code < 400:
                return r2
        return r


def javob(r):
    try:
        j = r.json()
        return "%s %s %s" % (r.status_code, j.get("statusString", ""), j.get("subStatusCode", ""))
    except ValueError:
        return "%s %s" % (r.status_code, r.text[:150])


def main():
    print("Terminal: %s" % MANZIL)
    foyd = input("Foydalanuvchi [admin]: ").strip() or "admin"
    parol = getpass.getpass("Terminal admin paroli (yozganda ko'rinmaydi): ")
    t = Terminal(foyd, parol)
    try:
        t.xodim("WBAX001")
    except requests.HTTPError as e:
        print("Kirib bo'lmadi: %s" % e)
        input("Enter — chiqish"); return

    reja = []
    tanlangan = [k.upper() for k in sys.argv[1:] if k.upper().startswith("WBAX")]
    for kod, ism in XODIMLAR:
        if tanlangan and kod not in tanlangan:
            continue
        u = t.xodim(kod)
        yuzi = int((u or {}).get("numOfFace", 0) or 0)
        rasm = os.path.join(PAPKA, kod + ".jpg")
        if u and yuzi > 0:
            print("  %s %-24s terminalda bor, yuzi bor — o'tkazib yuboriladi" % (kod, ism))
            continue
        reja.append((kod, ism, u is not None, rasm))
        print("  %s %-24s %s" % (kod, ism, "yuz qo'shiladi" if u else "xodim + yuz qo'shiladi"))
    if not reja:
        print("Hammasi joyida."); input("Enter — chiqish"); return
    if input("\nShu %d ta xodimni yuklaymizmi? (ha/yo'q): " % len(reja)).strip().lower() not in ("ha", "h", "yes", "y"):
        print("To'xtatildi, hech narsa o'zgarmadi."); input("Enter — chiqish"); return

    xato = 0
    for kod, ism, bor, rasm in reja:
        if not bor:
            r = t.xodim_qosh(kod, ism)
            if r.status_code >= 400:
                print("  XATO %s xodim: %s" % (kod, javob(r))); xato += 1; continue
        if not os.path.exists(rasm):
            print("  %s rasm yo'q: %s" % (kod, rasm)); xato += 1; continue
        r = t.yuz_qosh(kod, rasm)
        ok = r.status_code < 400
        print("  %s %s %-24s %s" % ("OK  " if ok else "XATO", kod, ism, javob(r)))
        xato += 0 if ok else 1
    print("\nTayyor. Xato: %d. Xatolilarni terminal kamerasida oldiring." % xato)
    input("Enter — chiqish")


class _Ikki:
    """Ekranga ham, yukla.log ga ham yozadi (parol yozilmaydi — getpass ekranga chiqarmaydi)."""
    def __init__(self, a, b): self.a, self.b = a, b
    def write(self, x): self.a.write(x); self.b.write(x); self.b.flush()
    def flush(self): self.a.flush(); self.b.flush()


if __name__ == "__main__":
    import traceback
    jurnal = open(os.path.join(PAPKA, "yukla.log"), "a", encoding="utf-8")
    sys.stdout = _Ikki(sys.stdout, jurnal)
    try:
        main()
    except Exception:
        print("\nXATO:")
        traceback.print_exc(file=sys.stdout)
        input("\nShu oynani rasmga oling, keyin Enter — chiqish")
