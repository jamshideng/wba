/**
 * Baza tiplari.
 *
 * Supabase ulangandan keyin buni avtomatik generatsiya qilish mumkin:
 *   npx supabase gen types typescript --project-id <id> > src/lib/types.ts
 * Hozircha 0001–0004 migratsiyalariga qo'lda mos yozilgan.
 */

export type UserRole = 'admin' | 'direktor' | 'manager' | 'qabulxona' | 'ustoz' | 'oquvchi' | 'ota_ona' | 'probniy'
export type AccountStatus = 'faol' | 'bloklangan'
export type StudentStatus = 'faol' | 'tanaffus' | 'ketgan'
export type GroupStatus = 'faol' | 'yopilgan'
export type DayType = 'toq' | 'juft' | 'dam_olish' | 'har_kuni'
export type EnrollmentStatus = 'faol' | 'tanaffus' | 'tugagan'
export type AttendanceStatus = 'keldi' | 'kelmadi'
/** 'payme' — faqat eski yozuvlar uchun (0088); yangi to'lovda tanlanmaydi. */
export type PaymentMethod = string
export type InvoiceStatus = 'ochiq' | 'yopilgan' | 'bekor'
/** Botdagi Probniylar: Probniy→yangi · Doimiy→yozildi · Kelmadi→kelmadi · Rad etdi→rad */
export type LeadStatus = 'yangi' | 'qongiroq' | 'keldi' | 'kelmadi' | 'yozildi' | 'rad' | 'xato'
/** Kalit royxatlar jadvalidan (0108) */
export type LeadSource = string
/** Kalit royxatlar jadvalidan (0108) */
export type WoblrReason = string
export type SalaryType = 'foiz' | 'oquvchi_soni' | 'fiks'
export type PaymentSource = 'crm' | 'sheets' | 'telegram'

export type Profile = {
  id: string
  rol: UserRole
  ism: string
  telefon: string | null
  /** Kirish uchun email — auth.users dan ko'chiriladi (0012) */
  email: string | null
  /** Ota-ona hisobi bog'langan o'quvchi (faqat rol=ota_ona uchun, 0019) */
  oquvchi_id: string | null
  /** 0102 — probniy kabineti bog'langan lid */
  lead_id?: string | null
  holat: AccountStatus
  created_at: string
  updated_at: string
  /** Ikki rolli xodim "Ustoz" rolini tanlaganda — haqiqiy roli (rol = 'ustoz') */
  asl_rol?: UserRole
}

export type Subject = {
  id: string
  nom: string
  qisqa_tavsif: string | null
  yosh_chegarasi: string | null
  tartib: number
  saytda: boolean
  holat: GroupStatus
}

export type Level = {
  id: number
  subject_id: string
  nom: string
  tartib: number
  /** To'ldirilgan bo'lsa — ustoz qo'shgan, faqat shu guruhda ko'rinadi (0110) */
  group_id?: string | null
}

export type Teacher = {
  id: string
  profile_id: string | null
  ism: string
  /** 0116 — Telegram username (@ siz) */
  telegram_user?: string | null
  ismi: string
  familiya: string | null
  telefon: string | null
  telegram_id: number | null
  maosh_turi: SalaryType | null
  maosh_qiymati: number | null
  holat: AccountStatus
  created_at: string
  updated_at: string
}

export type Student = {
  id: string
  profile_id: string | null
  /** 0116 — ota-ona hisobi (profiles.id) */
  ota_ona_id?: string | null
  fish: string
  ismi: string
  familiya: string | null
  tugilgan_sana: string | null
  ota_tel: string | null
  ona_tel: string | null
  shaxsiy_tel: string | null
  qoshilgan_sana: string
  holat: StudentStatus
  izoh: string | null
  /** Arxivga o'tgan kun va sabab (0030) */
  arxiv_sana: string | null
  arxiv_sabab: string | null
  /** 0083 — ketish sababi turi (lib/ketish.ts) */
  ketish_sababi: string | null
  /** 0046 — tanaffusdagi o'quvchi qachon qaytadi va nega */
  qaytish_sana: string | null
  tanaffus_sabab: string | null
  created_at: string
  updated_at: string
}

export type Group = {
  id: string
  nom: string
  subject_id: string | null
  level_id: number | null
  teacher_id: string | null
  boshlanish: string
  tugash: string
  kun_turi: DayType
  /** ISO hafta kunlari (1 = dushanba … 7 = yakshanba) — 0028 */
  kunlar: number[]
  oylik_narx: number
  sigim: number
  /** 0093 — umumiy | individual | mini | ielts (maosh stavkasi) */
  turi: 'umumiy' | 'individual' | 'mini' | 'ielts'
  holat: GroupStatus
  /** 0157 — dars xonasi; bir xonada bir vaqtda bitta faol guruh */
  xona_id: number | null
  created_at: string
  updated_at: string
}

/** 0157 — dars xonasi. O'chirilmaydi: faol = false. */
export type Xona = {
  id: number
  raqam: number
  nom: string
  /** Nechta o'quvchi sig'adi; oshsa — faqat ogohlantirish */
  sigim: number
  faol: boolean
  created_at: string
  updated_at: string
}

export type Enrollment = {
  id: string
  /** Sheets qatorining ID'si (Q001 / T0001 / P001); CRM'da yaratilganda null */
  sheets_id: string | null
  student_id: string
  group_id: string
  boshlandi: string
  tugadi: string | null
  chegirma_summa: number
  /** 0 — chegirma yo'q, N — N oy, null — muddatsiz */
  chegirma_oy: number | null
  chegirma2_summa: number
  chegirma2_oy: number | null
  chegirma_sabab: string | null
  /** VIP — to'lamaydi (0030) */
  vip: boolean
  vip_dan: string | null
  holat: EnrollmentStatus
  /** Shu fandan ketish sababi (0124) — royxatlar.ketish_sabab */
  ketish_sababi: string | null
  ketish_izoh: string | null
  created_at: string
  updated_at: string
}

/** v_arxiv_fanlar (0124): o'quvchi faol, lekin shu fanni endi o'qimaydi */
export type ArxivFan = {
  enrollment_id: string
  student_id: string
  fish: string
  group_id: string
  guruh: string
  subject_id: string | null
  fan: string | null
  teacher_id: string | null
  ustoz: string | null
  boshlandi: string
  tugadi: string | null
  ketish_sababi: string | null
  ketish_izoh: string | null
  qarz: number
}

export type Lesson = {
  id: string
  group_id: string
  sana: string
  mavzu: string | null
  otkazildi: boolean
  zamena_teacher_id: string | null
  zamena_sabab: string | null
  zamena_kiritdi: string | null
  /** 0079 — bu dars shu sanaga ko'chirilgan / shu sanadan ko'chirib kelingan */
  kochirildi_ga: string | null
  kochirilgan_dan: string | null
  kochirish_sabab: string | null
  created_at: string
}

export type Attendance = {
  id: string
  lesson_id: string
  student_id: string
  holat: AttendanceStatus
  belgiladi: string | null
  created_at: string
  updated_at: string
}

export type Woblr = {
  id: number
  student_id: string
  lesson_id: string | null
  teacher_id: string | null
  bergan_profile: string | null
  ball: number
  sabab: WoblrReason
  izoh: string | null
  /** 0064 — qaysi guruh limitidan */
  group_id?: string | null
  created_at: string
}

/** 0073 — sinov darsidagi bolaga woblar (doimiy bo'lsa woblr ga ko'chadi) */
export type ProbniyWoblar = {
  id: number
  lead_id: string
  lesson_id: string | null
  group_id: string | null
  teacher_id: string | null
  bergan_profile: string | null
  ball: number
  sabab: WoblrReason
  created_at: string
}

export type WoblrReward = {
  id: string
  nom: string
  tavsif: string | null
  narx_ball: number
  qolgan_soni: number
  holat: GroupStatus
  created_at: string
  /** Woblar Market (0040) */
  toifa: string | null
  rasm_url: string | null
  /** 0042 — barcha rasmlar, birinchisi = rasm_url */
  rasmlar: string[]
  /** 0042 — sotuvda: hozir bor; oldindan: oldindan buyurtma, keyin keladi */
  rejim: 'sotuvda' | 'oldindan'
  kelish_sana: string | null
  cheksiz: boolean
  tartib: number
  updated_at: string
}

/** Woblar Market buyurtmasi (0040) */
export type WoblrRedemption = {
  id: string
  student_id: string
  /** 0043: mahsulot o'chirilsa bo'shaydi — nomi mahsulot_nomi'da qoladi */
  reward_id: string | null
  ball: number
  berdi: string | null
  created_at: string
  kod: string | null
  soni: number
  holat: 'buyurtma' | 'kutilmoqda' | 'berildi' | 'bekor'
  mahsulot_nomi: string | null
  keldi_vaqt: string | null
  berildi_vaqt: string | null
  bekor_sabab: string | null
  bekor_qildi: string | null
}

export type Invoice = {
  id: string
  enrollment_id: string
  davr: string
  summa: number
  chegirma: number
  /** Shu oyga qo'lda ayirilgan summa (0029) */
  tuzatish: number
  holat: InvoiceStatus
  created_at: string
  updated_at: string
}

export type Payment = {
  id: number
  /** Sheets qatorining ID'si (Q001 / T0001 / P001); CRM'da yaratilganda null */
  sheets_id: string | null
  student_id: string
  enrollment_id: string | null
  sana: string
  davr: string
  summa: number
  /** Ko'chirilgan to'lovda usul bo'lmasligi mumkin — manbada yozilmagan */
  usul: PaymentMethod | null
  manba: PaymentSource
  tasdiqlangan: boolean
  tasdiqladi: string | null
  tasdiqlangan_vaqt: string | null
  qabul_qildi: string | null
  bekor: boolean
  bekor_sabab: string | null
  izoh: string | null
  /** 0147: naqd qaytarish — summa manfiy */
  qaytarish: boolean
  created_at: string
  updated_at: string
}

export type Lead = {
  /** 0117 — sinov darsidagi bolaning ota-onasi */
  ota_ona_id?: string | null
  id: string
  /** Sheets qatorining ID'si (Q001 / T0001 / P001); CRM'da yaratilganda null */
  sheets_id: string | null
  ism: string
  telefon: string
  subject_id: string | null
  manba: LeadSource
  holat: LeadStatus
  izoh: string | null
  student_id: string | null
  group_id: string | null
  tugilgan_sana: string | null
  sinov_sana: string | null
  /** 0101 — "Sinov darsi" ustuniga o'tgan kun */
  sinov_otkazildi: string | null
  /** 0119 — joriy guruh jurnalida shu kundan */
  guruh_dan: string | null
  /** 0059 · keyingi aloqa sanasi (Toshkent), teglar, bosqich sababi */
  keyingi_aloqa: string | null
  teglar: string[]
  sabab: string | null
  aloqa_soni: number
  oxirgi_aloqa: string | null
  created_at: string
  updated_at: string
}

/** 0001 · o'chirilmaydigan iz: kim, qachon, nimani o'zgartirdi */
export type AuditLog = {
  id: number
  profile_id: string | null
  amal: string
  jadval: string
  obyekt_id: string | null
  eski: unknown
  yangi: unknown
  created_at: string
}

export type Setting = {
  kalit: string
  qiymat: unknown
  tavsif: string | null
  ozgartirdi: string | null
  updated_at: string
}

/* ---------- View'lar ---------- */

/** Yozilish kesimida: 0002_functions.sql dagi v_enrollment_balance */
export type EnrollmentBalance = {
  enrollment_id: string
  student_id: string
  group_id: string
  hisoblangan: number
  chegirma: number
  tolangan: number
  tasdiqlangan: number
  qarz: number
}

export type StudentBalance = {
  student_id: string
  fish: string
  holat: StudentStatus
  hisoblangan: number
  chegirma: number
  tolangan: number
  tasdiqlangan: number
  qarz: number
}

export type Qarzdor = {
  student_id: string
  fish: string
  qarz: number
  ota_tel: string | null
  ona_tel: string | null
  shaxsiy_tel: string | null
  guruhlar: string | null
}

export type DashboardStats = {
  oquvchilar: number
  guruhlar: number
  ustozlar: number
  qarzdorlar: number
  jami_qarz: number
  joriy_oy_tushumi: number
  joriy_oy_tolovlari: number
  chegirma: number
  tasdiqlanmagan_soni: number
  tasdiqlanmagan_summa: number
  /** Faol yozilishlar — 2 fanli bola 2 marta (0041) */
  fan_boyicha: number
}

export type TeacherStats = {
  teacher_id: string
  ism: string
  holat: AccountStatus
  guruhlar: number
  oquvchilar: number
  tushum: number
  qarz: number
}

export type TeacherMonthlyIncome = {
  teacher_id: string
  ism: string
  davr: string
  tushum: number
  tolovlar: number
}

export type GroupStats = {
  group_id: string
  nom: string
  teacher_id: string | null
  oylik_narx: number
  oquvchilar: number
  tushum: number
  qarz: number
}

export type AttendanceMonthly = {
  student_id: string
  davr: string
  group_id: string
  darslar: number
  kelgan: number
  foiz: number
}

export type WoblrBalance = {
  student_id: string
  fish: string
  jami_ball: number
  sarflangan: number
  balans: number
  oxirgi: string | null
}

export type MonthlyIncome = {
  davr: string
  tushum: number
  tolovlar: number
  tasdiqlangan: number | null
}

export type WoblrTarixQatori = {
  id: number
  vaqt: string
  dars_sana: string | null
  student_id: string
  fish: string
  group_id: string | null
  guruh: string | null
  fan: string | null
  bergan_profile: string | null
  bergan: string
  ball: number
  sabab: WoblrReason
  izoh: string | null
}

export type LeaderboardRow = {
  orin: number
  student_id: string
  fish: string
  ball: number
}

/* ---------- Telegram bot va e'lonlar (0021) ---------- */

export type TelegramKim = 'oquvchi' | 'ota_ona' | 'ustoz' | 'xodim'

/** 0133 — tadbirga ro'yxat (bot orqali, faqat admin o'qiydi) */
export type TadbirRoyxat = {
  id: number
  tadbir: string
  tg_id: number
  tg_ism: string | null
  tg_username: string | null
  ism: string | null
  yosh: number | null
  mehmon: number
  holat: 'ism' | 'yosh' | 'mehmon' | 'tayyor'
  created_at: string
  updated_at: string
}

export type TelegramUlanish = {
  id: number
  chat_id: number
  kim: TelegramKim
  student_id: string | null
  teacher_id: string | null
  profile_id: string | null
  telefon: string | null
  tg_ism: string | null
  holat: 'faol' | 'bloklagan'
  created_at: string
  updated_at: string
}

export type ElonTuri = 'umumiy' | 'tolov' | 'test' | 'majlis'
export type ElonFiltr = { guruh?: string; fan?: string; qarzdor?: boolean }

export type Elon = {
  id: number
  turi: ElonTuri
  matn: string
  kimga: TelegramKim[]
  filtr: ElonFiltr
  yaratdi: string | null
  created_at: string
  yuborildi_at: string | null
  jami: number
  yetkazildi: number
  xato: number
}

export type ElonYetkazish = {
  id: number
  elon_id: number
  chat_id: number
  kim: TelegramKim
  student_id: string | null
  holat: 'navbatda' | 'yetkazildi' | 'xato' | 'bloklagan'
  xato_matn: string | null
  yuborildi_at: string | null
}

/** elon_oluvchilar() — chat_id bo'sh bo'lsa, odam botga ulanmagan */
export type ElonOluvchi = {
  kim: TelegramKim
  nishon: string
  ism: string
  chat_id: number | null
  student_id: string | null
  qarz: number | null
}

export type UlanishNatija = { kim: TelegramKim; ism: string }

/** keyingi_darslar() — guruh jadvalidan hisoblangan keyingi dars (0020). */
export type KeyingiDars = {
  group_id: string
  nom: string
  sana: string
  boshlanish: string
  tugash: string
}

/** 0007_davomat.sql · bugun darsi bor guruhlar */
export type BugungiDars = {
  group_id: string
  nom: string
  teacher_id: string | null
  boshlanish: string
  tugash: string
  kun_turi: DayType
  sana: string
  lesson_id: string | null
  belgilangan: boolean
  oquvchilar: number
  kunlar: number[]
  zamena_teacher_id: string | null
  zamena_ism: string | null
  kochirilgan_dan: string | null
}

/** 0029 · oyma-oy qo'lda ayirish */
export type Tuzatish = {
  id: number
  enrollment_id: string
  davr: string
  summa: number
  sabab: string
  kiritdi: string | null
  bekor: boolean
  bekor_sabab: string | null
  bekor_qildi: string | null
  created_at: string
  /** 0147: qolda — summa qo'lda (28.11 gacha hammasi); darslar — tanlangan kelmagan darslar */
  turi: 'qolda' | 'darslar'
  /** 0147: ustoz qismi (faqat darslar) */
  maosh_holati: 'oylikda' | 'kutilmoqda' | 'keyingi_oy' | 'otkazildi' | null
  qaytarish: 'keyingi_oy' | 'naqd'
  payment_id: number | null
  tekshirdim: boolean
  maosh_qaror_qildi: string | null
  maosh_qaror_vaqti: string | null
}

/** 0147: tuzatish qaysi darslar uchun */
export type TuzatishDars = {
  id: number
  tuzatish_id: number
  enrollment_id: string
  lesson_id: string
  sana: string
  teacher_id: string | null
  maosh_harakat_id: number | null
  bekor: boolean
  created_at: string
}

/** 0147: maosh_ayirmalar() qatori */
export type MaoshAyirma = {
  teacher_id: string; group_id: string; guruh: string; student_id: string; fish: string
  sana: string; sabab: 'ketma_ket' | 'tuzatish'; summa: number
}

/** Markaz xarajati (0033). O'chirilmaydi — bekor qilinadi. */
export type Xarajat = {
  id: number
  sana: string
  toifa: string
  summa: number
  izoh: string | null
  kiritgan: string | null
  bekor: boolean
  bekor_sabab: string | null
  created_at: string
  updated_at: string
}

/** Ustoz maosh stavkasi (0066) — teachers'dan alohida, hammaga ochiq emas */
export type TeacherSalary = {
  teacher_id: string
  turi: SalaryType
  qiymati: number
  updated_at: string
}

/** Maoshga qo'lda: avans (−), bonus (+), jarima (−). O'chirilmaydi — bekor qilinadi */
export type MaoshHarakat = {
  id: number
  teacher_id: string | null
  /** Xodim (admin) yozuvi — 0077; teacher_id bilan bittasi */
  profile_id: string | null
  davr: string
  /** oquvchi_tuzatish (0147) — qulflangan oy tuzatishi keyingi oylikdan ayiriladi */
  turi: 'avans' | 'bonus' | 'jarima' | 'tuzatish' | 'oquvchi_tuzatish'
  summa: number
  izoh: string | null
  kiritgan: string | null
  bekor: boolean
  bekor_sabab: string | null
  created_at: string
  updated_at: string
}

/** ustoz_maosh(davr) qatori (0075). aniqmas — kimdir stavkasiz guruhda */
export type UstozMaosh = {
  teacher_id: string
  ism: string
  stavka: number | null
  oquvchilar: number
  hisob: number
  avans: number
  bonus: number
  jarima: number
  tuzatish: number
  yakuniy: number
  aniqmas: boolean
  tasdiqlangan: boolean
  /** 0118 — doimiy summalar yig'indisi (soliq — manfiy) va tafsiloti */
  doimiy: number
  doimiy_tafsilot: { nom: string; summa: number }[]
}

/** maosh_turlar (0118) — Jamshid yaratadigan doimiy tur. ishora -1 ayiriladi, 1 qo'shiladi */
export type MaoshTur = { id: number; nom: string; ishora: -1 | 1; faol: boolean }

/** maosh_doimiy (0118) — ustozga doimiy summa, dan..gacha oylarida */
export type MaoshDoimiy = { id: number; teacher_id: string; tur_id: number; summa: number; dan: string; gacha: string | null }

/** xodim_maosh(davr) qatori (0077) — admin/qabulxona/manager oyligi */
export type XodimMaosh = {
  profile_id: string
  ism: string
  rol: UserRole
  oylik: number | null
  avans: number
  bonus: number
  jarima: number
  tuzatish: number
  yakuniy: number
  tasdiqlangan: boolean
}

/** ustoz_maosh_tafsilot() elementi — bitta o'quvchi (qatnashuv) bo'yicha hisob */
export type MaoshTafsilot = {
  group_id: string
  guruh: string
  student_id: string
  fish: string
  stavka: number | null
  n: number
  darslar: number
  ayirildi: number
  hisob_darslar: number
  summa: number | null
  zamena: boolean
}

/** takroriy_oquvchilar() qatori (0067) — bitta odam ikki ID bilan bo'lishi mumkin */
export type TakroriyJuft = {
  a_id: string
  a_fish: string
  a_holat: StudentStatus
  b_id: string
  b_fish: string
  b_holat: StudentStatus
  oxshashlik: number
  sabab: string
}

/** Tizimga kirmaydigan xodim — farrosh, qorovul … (0068) */
export type BoshqaXodim = {
  id: number
  ism: string
  lavozim: string
  telefon: string | null
  oylik: number | null
  ishga_kirgan: string | null
  holat: 'faol' | 'ketgan'
  izoh: string | null
  created_at: string
  updated_at: string
}

/** 0151 — Face ID terminalidagi xodim raqami (WBAX001) */
export type FaceidShaxs = {
  kod: string
  ism: string
  teacher_id: string | null
  profile_id: string | null
  boshqa_xodim_id: number | null
  faol: boolean
  created_at: string
  updated_at: string
}

/** 0153 — Face ID kechikish taklifi */
export type FaceidKechikish = {
  id: number
  sana: string
  kod: string
  teacher_id: string | null
  profile_id: string | null
  group_id: string | null
  reja: string
  keldi: string | null
  daqiqa: number | null
  holat: 'kutilmoqda' | 'tasdiqlandi' | 'rad' | 'qolda_bor' | 'otmagan'
  kechikish_id: string | null
  korib_chiqdi: string | null
  korib_chiqilgan: string | null
  xabar_yuborildi: boolean
  created_at: string
}

/** 0152 — v_xodim_otishlar: kunning hamma o'tishlari, tanaffussiz vaqt */
export type XodimOtish = {
  kod: string
  ism: string
  teacher_id: string | null
  profile_id: string | null
  boshqa_xodim_id: number | null
  sana: string
  otishlar: string[]
  soni: number
  keldi: string
  ketdi: string
  umumiy_daqiqa: number | null
  ichkarida_daqiqa: number | null
  toq: boolean
}

/** 0151 — v_xodim_davomat_kun: kuniga birinchi kelish va oxirgi ketish */
export type XodimDavomatKun = {
  kod: string
  ism: string
  teacher_id: string | null
  profile_id: string | null
  boshqa_xodim_id: number | null
  sana: string
  keldi: string
  ketdi: string
  soni: number
}

/** davomat_saqla() qaytaradigan natija */
export type DavomatNatija = {
  dars_id: string
  davomat: number
  ball: number
}

/** 0047 · Sayt ichidagi bildirishnoma */
export type Bildirishnoma = {
  id: number
  turi: 'eslatma' | 'elon' | 'reklama' | 'sorovnoma'
  sarlavha: string
  matn: string | null
  havola: string | null
  havola_matn: string | null
  kimga: TelegramKim[]
  filtr: ElonFiltr & { oquvchi?: string; ustoz?: string; profil?: string; rol?: 'manager' } // oquvchi — 0056, ustoz — 0058, profil/rol — 0077; faqat bildirishnomada
  muhim: boolean
  kop_tanlov: boolean
  natija_ochiq: boolean
  boshlanish: string
  tugash: string | null
  holat: 'faol' | 'yopilgan'
  yaratdi: string | null
  /** 0071: null — admin yozgan; 'woblar', 'qarz' (qarzdorlarga eslatma) … — avtomatik/tizim */
  manba?: string | null
  created_at: string
}

/** 0045 · hisobot_grafik() — kunlik qatorlar va trend */
export type HisobotGrafik = {
  kunlar: { sana: string; tushum: number; belgi: number; kelgan: number; yangi: number }[]
  joriy: { tushum: number; tolov: number; belgi: number; kelgan: number; yangi: number }
  oldingi: { tushum: number; belgi: number; kelgan: number; yangi: number }
  guruhlar: { id: string; nom: string; tushum: number }[]
  qarzdorlar: number
}

/** 0044 · Hisobotlar bo'limlari */
export type HisobotMoliya = {
  oylar: { davr: string; hisoblangan: number; chegirma: number; vip: number; tuzatish: number; yigilgan: number; yozilish: number }[]
  qarz_oylar: { davr: string; qarz: number }[]
  qarz: number
  qarzdor_yozilish: number
  oldindan: number
  keyingi_davr: string
  keyingi_kutilgan: number
  boglanmagan_tolov: number
}
/** 0091 — oy uchun tushum ÷ shu oyda o'qigan fanlar ("bola + fan" juftlari) */
export type HisobotOrtacha = {
  davr: string
  tushum: number
  fan: number
  vip_fan: number
  bola: number
  /** 0134 — yakshanbasiz kunlar, kunlik rasmiy fanlarning o'rtachasi (a), shundan VIP */
  kunlar: number
  orta_fan: number
  orta_vip: number
  fanlar: { nom: string; soni: number; tushum: number; orta: number }[]
}[]
/** 0092 — ilovani (PWA) o'rnatganlar */
export type HisobotIlova = {
  odam: number
  qurilma: number
  hafta: number
  rollar: Record<string, number>
  platformalar: Record<string, number>
  boshlangan: string | null
  /** 0099 — kim o'rnatgan */
  royxat?: { ism: string; rol: string; platformalar: string[]; birinchi: string; oxirgi: string }[]
}
export type HisobotOquvchilar = {
  oylar: {
    davr: string; yangi_bola: number; yangi_fan: number; ketgan_bola: number; tugagan_fan: number
    faol_bola: number; faol_fan: number; probniy: number; probniy_yozildi: number
  }[]
  fanlar: { fan: string; yozilish: number; bola: number; guruh: number }[]
  faol_bola: number
  faol_fan: number
  ikki_fanli: number
  vip: number
  arxiv: number
}
export type HisobotUstoz = {
  id: string; ism: string; guruh: number; yozilish: number; belgi: number; kelgan: number
  dars: number; tushum: number; qarz: number; woblar: number
}
export type HisobotDavomat = {
  jami_belgi: number
  jami_kelgan: number
  /** 0062 — jadval bo'yicha darslar (bugungacha) */
  darslar: { reja: number; otildi: number; belgilanmagan: number }
  /** 0062 — kutilgan belgi = dars kuni × o'sha kuni guruhdagi o'quvchi */
  belgilar: { kutilgan: number; keldi: number; kelmadi: number; belgilanmagan: number }
  haftalar: { hafta: string; belgi: number; kelgan: number }[]
  guruhlar: {
    id: string; nom: string; ustoz: string; oquvchi: number; belgi: number; kelgan: number
    dars_reja: number; dars_otildi: number
    kutilgan: number; s_keldi: number; s_kelmadi: number; s_belgilanmagan: number
  }[]
  qoldiruvchilar: { student_id: string; fish: string; guruh: string; belgi: number; kelmadi: number }[]
}

/** 0010 · tushum_hisobot() natijasi */
export type HisobotQator = { nom: string; summa: number; soni: number }
export type Hisobot = {
  /** 0147: kirim (qaytarishsiz) */
  tushum: number
  /** 0147: naqd qaytarilgan (musbat son) */
  qaytarish: number
  /** 0147: sof = tushum − qaytarish */
  sof: number
  /** 0147: qaytarishlar sanalmaydi */
  soni: number
  odam: number
  tasdiqlanmagan: number
  usul: HisobotQator[]
  ustoz: HisobotQator[]
  yonalish: HisobotQator[]
  kunlar: { sana: string; summa: number; soni: number }[]
  davomat: { belgilar: number; kelgan: number; kelmadi: number }
  darslar: { kutilgan: number; qilinmagan: number }
  qilinmagan: { ustoz: string; nom: string; sana: string }[]
  probniy: { jami: number; kutilmoqda: number; yozildi: number; kelmadi: number; rad: number }
}

/* ---------- 0059 · Vazifalar ---------- */

export type VazifaTuri = string
export type VazifaHolat = 'yangi' | 'jarayonda' | 'bajarildi' | 'bekor'
export type VazifaMuhimlik = 'past' | 'orta' | 'yuqori'

export type Vazifa = {
  id: string
  nom: string
  turi: VazifaTuri
  muddat: string
  holat: VazifaHolat
  muhimlik: VazifaMuhimlik
  lead_id: string | null
  student_id: string | null
  masul: string | null
  izoh: string | null
  avto: boolean
  yaratdi: string | null
  bajardi: string | null
  bajarildi_at: string | null
  created_at: string
  updated_at: string
}

/* ---------- 0060 · Ustozlar kechikishi ---------- */

export type UstozKechikish = {
  id: string
  sheets_id: string | null
  sana: string
  group_id: string | null
  teacher_id: string
  daqiqa: number
  sabab: string | null
  kiritilgan: string | null
  kiritdi: string | null
  created_at: string
  updated_at: string
}

export type UstozKechikishOylik = {
  teacher_id: string
  ism: string
  davr: string
  soni: number
  daqiqa: number
  eng_kop: number
}

/* ---------- Supabase klient uchun sxema ---------- */

/* 0142 — kitoblar hisobi */
export type Kitob = {
  id: string; nom: string; subject_id: string | null; holat: 'faol' | 'arxiv'; izoh: string | null; rasm_url: string | null
  created_by: string | null; created_at: string; updated_at: string
}
export type KitobKirim = {
  id: string; sana: string; kitob_id: string; soni: number; izoh: string | null
  kiritdi: string | null; created_at: string
  bekor: boolean; bekor_sabab: string | null; bekor_qildi: string | null; bekor_vaqt: string | null; tahrir_vaqt: string | null
}
/* 0159 - qo'lda sanoq (ombordagi haqiqiy son) */
export type KitobTuzatish = {
  id: string; kitob_id: string; farq: number; oldin: number; keyin: number; sabab: string
  kiritdi: string | null; created_at: string
}
export type KitobBuyurtma = {
  id: string; kod: string; kitob_id: string; kitob_nomi: string; teacher_id: string | null; group_id: string | null
  soni: number; holat: 'kutilmoqda' | 'berildi' | 'bekor' | 'qaytarildi'; buyurtmachi: string | null; berdi: string | null
  berildi_vaqt: string | null; bekor_sabab: string | null; bekor_qildi: string | null; bekor_vaqt: string | null
  created_at: string
}
/* 0144 — ustoz kitob taklifi */
export type KitobTaklifHolati = 'yangi' | 'buyurtma_qilindi' | 'keldi' | 'rad_etildi' | 'bekor_qilindi'
export type KitobTaklif = {
  id: string; teacher_id: string; nom: string; subject_id: string; soni: number; sabab: string
  rasm_url: string; havola: string | null; holat: KitobTaklifHolati; javob: string | null; kitob_id: string | null
  kalit: string; created_by: string | null; ozgartirdi: string | null; ozgartirish_vaqt: string | null
  created_at: string; updated_at: string
}
export type KitobBuyurtmaOquvchi = {
  id: string; buyurtma_id: string; student_id: string; holat: 'faol' | 'olib_tashlandi' | 'qaytarildi'
  sabab: string | null; ozgartirdi: string | null; ozgartirish_vaqt: string | null; created_at: string
}

type Table<Row, Insert = Partial<Row>, Update = Partial<Row>> = {
  Row: Row
  Insert: Insert
  Update: Update
  Relationships: []
}

type View<Row> = { Row: Row; Relationships: [] }

export type Database = {
  public: {
    Tables: {
      profiles: Table<Profile>
      telegram_ulanish: Table<TelegramUlanish>
      tadbir_royxat: Table<TadbirRoyxat>
      elonlar: Table<Elon>
      bildirishnomalar: Table<Bildirishnoma>
      bildirishnoma_variantlar: Table<{ id: number; bildirishnoma_id: number; savol_id: number; matn: string; tartib: number }>
      bildirishnoma_savollar: Table<{ id: number; bildirishnoma_id: number; matn: string; kop_tanlov: boolean; tartib: number }>
      elon_yetkazish: Table<ElonYetkazish>
      subjects: Table<Subject>
      levels: Table<Level>
      maosh_tolovlar: Table<{ id: number; davr: string; turi: 'avans' | 'maosh'; teacher_id: string | null; profile_id: string | null; boshqa_xodim_id: number | null; summa: number; sana: string; izoh: string | null; xarajat_id: number; bekor: boolean }>
      maosh_turlar: Table<MaoshTur>
      maosh_doimiy: Table<MaoshDoimiy & { updated_at: string }>
      guruh_jadvali: Table<{ group_id: string; dan: string; kunlar: number[] }>
      teachers: Table<Teacher>
      /** 0126 — ustoz profili (CV, obyektivka) */
      teacher_profil: Table<import('./ustoz-profil').Profil & { tasdiqladi: string | null; updated_at: string }>
      teacher_sertifikat: Table<import('./ustoz-profil').Sertifikat & { teacher_id: string; tartib: number; created_at: string }>
      teacher_yutuq: Table<import('./ustoz-profil').Yutuq & { teacher_id: string; tartib: number; created_at: string }>
      teacher_talim: Table<import('./ustoz-profil').Talim & { teacher_id: string; created_at: string }>
      teacher_mehnat: Table<import('./ustoz-profil').Mehnat & { teacher_id: string; created_at: string }>
      teacher_shaxsiy: Table<import('./ustoz-profil').Shaxsiy & { teacher_id: string; updated_at: string }>
      teacher_profil_tarix: Table<Omit<import('./ustoz-profil').Tarix, 'profiles'> & { teacher_id: string; yozuv_id: string | null; kim: string | null }>
      students: Table<Student>
      groups: Table<Group>
      xonalar: Table<Xona>
      enrollments: Table<Enrollment>
      lessons: Table<Lesson>
      attendance: Table<Attendance>
      woblr: Table<Woblr>
      probniy_woblar: Table<ProbniyWoblar>
      woblr_rewards: Table<WoblrReward>
      woblr_redemptions: Table<WoblrRedemption>
      kitoblar: Table<Kitob>
      kitob_kirim: Table<KitobKirim>
      kitob_tuzatish: Table<KitobTuzatish>
      kitob_buyurtmalar: Table<KitobBuyurtma>
      kitob_buyurtma_oquvchilar: Table<KitobBuyurtmaOquvchi>
      kitob_takliflar: Table<KitobTaklif>
      woblr_takliflar: Table<import('./market').Taklif>
      invoices: Table<Invoice>
      payments: Table<Payment>
      leads: Table<Lead>
      crm_vazifalar: Table<Vazifa>
      ustoz_kechikish: Table<UstozKechikish>
      tuzatishlar: Table<Tuzatish>
      muzlatishlar: Table<MuzlatishQator>
      tuzatish_darslar: Table<TuzatishDars>
      xarajatlar: Table<Xarajat>
      teacher_salaries: Table<TeacherSalary>
      maosh_harakatlar: Table<MaoshHarakat>
      dars_kam_eslatma: Table<{ group_id: string; davr: string; soni: number; teacher_id: string | null; yuborildi: boolean; created_at: string }>
      xodim_oylik: Table<{ profile_id: string; summa: number; updated_at: string }>
      /** 0125 — davomat qilinmasa ustozga eslatma */
      davomat_eslatma: Table<{
        id: number; group_id: string; sana: string; turi: 1 | 2; teacher_id: string | null
        jami: number | null; belgilangan: number | null
        telegram: 'kutilmoqda' | 'yetkazildi' | 'ulanmagan' | 'xato'; telegram_xato: string | null
        bildirishnoma_id: number | null; hal_qilindi_at: string | null; created_at: string
      }>
      push_obunalar: Table<{ id: number; profile_id: string; endpoint: string; p256dh: string; auth: string; qurilma: string | null; created_at: string }>
      nazorat_hodisalar: Table<{
        id: number; turi: string; sana: string; teacher_id: string | null; profile_id: string | null
        group_id: string | null; student_id: string | null; lead_id: string | null; vazifa_id: string | null
        payment_id: number | null; tafsilot: string; kalit: string; holat: 'yangi' | 'ogohlantirildi' | 'yopildi'
        yopdi: string | null; yopish_izoh: string | null; yuborildi: boolean; created_at: string
      }>
      ogohlantirishlar: Table<{
        id: number; hodisa_id: number | null; teacher_id: string | null; profile_id: string | null
        davr: string; matn: string; berdi: string | null; bekor: boolean; created_at: string
      }>
      maosh_oylar: Table<{ davr: string; holat: 'tasdiqlangan'; tasdiqladi: string | null; tasdiqlangan_at: string }>
      boshqa_xodimlar: Table<BoshqaXodim>
      // 0151 — Face ID terminali (xodimlar davomati)
      faceid_shaxs: Table<FaceidShaxs>
      faceid_hodisa: Table<{ id: number; qurilma: string; serial_no: number; kod: string; vaqt: string; qabul: string }>
      faceid_qurilma: Table<{ qurilma: string; oxirgi_aloqa: string; oxirgi_serial: number | null; holat: Record<string, unknown> }>
      faceid_kechikish: Table<FaceidKechikish>
      oquvchi_takror_emas: Table<{ a: string; b: string; belgiladi: string | null; created_at: string }>
      royxatlar: Table<{ tur: string; kalit: string; nom: string; tartib: number; faol: boolean; tizim: boolean; created_at: string }>
      dam_kunlar: Table<{ sana: string; sabab: string; kiritdi: string | null; created_at: string }>
      // 0104 — oylik test
      oylik_testlar: Table<import('./oylik-test').OylikTest & { kiritdi: string | null; created_at: string; updated_at: string }>
      oylik_test_natijalar: Table<{
        id: string; test_id: string; student_id: string; keldi: boolean; ball: number | null
        bolim_ballar: (number | null)[] | null; foiz: number | null; izoh: string | null
        elon_qilingan: boolean; elon_vaqti: string | null; elon_qildi: string | null
        kiritdi: string | null; created_at: string; updated_at: string
      }>
      settings: Table<Setting>
      audit_log: Table<AuditLog>
    }
    Views: {
      v_enrollment_balance: View<EnrollmentBalance>
      v_student_balance: View<StudentBalance>
      v_qarzdorlar: View<Qarzdor>
      v_dashboard: View<DashboardStats>
      v_teacher_stats: View<TeacherStats>
      v_ustoz_toldirish: View<import('./ustoz-profil').Toldirish & { teacher_id: string; holat: string; saytda: boolean }>
      v_teacher_monthly_income: View<TeacherMonthlyIncome>
      v_group_stats: View<GroupStats>
      v_attendance_monthly: View<AttendanceMonthly>
      v_woblr_balance: View<WoblrBalance>
      v_monthly_income: View<MonthlyIncome>
      v_bugungi_darslar: View<BugungiDars>
      v_ustoz_kechikish_oylik: View<UstozKechikishOylik>
      v_xodim_davomat_kun: View<XodimDavomatKun>
      v_xodim_otishlar: View<XodimOtish>
      v_oylik_natijalar: View<import('./oylik-test').OylikNatija>
      v_arxiv_fanlar: View<ArxivFan>
      v_arxiv_oquvchilar: View<{ student_id: string; fish: string; arxiv_sana: string | null; arxiv_sabab: string | null; qarz: number; guruhlar: string | null; ketish_sababi: string | null }>
    }
    Functions: {
      tugilgan_kunlar: { Args: { p_kun: string; p_oldin?: number }; Returns: import('./tugilgan-kun').TugilganKunlar }
      tugilgan_band: { Args: { p_kun: string }; Returns: boolean }
      ustoz_profil_xabar: { Args: { p_teacher: string; p_bolim?: string | null }; Returns: { soni: number; tg: import('./ustoz-profil-xabar').TgManzil[] } }
      ustoz_cv_tasdiqla: { Args: { p_teacher: string }; Returns: { tg: import('./ustoz-profil-xabar').TgManzil[] } }
      ustoz_cv_qaytar: { Args: { p_teacher: string; p_izoh: string }; Returns: { tg: import('./ustoz-profil-xabar').TgManzil[] } }
      ustoz_cv_nusxa: { Args: { p_teacher: string }; Returns: Record<string, unknown> | null }
      faceid_kechikish_hal: { Args: { p_id: number; p_tasdiq: boolean }; Returns: string }
      faceid_kechikish_yig: { Args: Record<string, never>; Returns: number }
      faceid_xabarlar: { Args: Record<string, never>; Returns: string[] }
      faceid_chatlar: { Args: Record<string, never>; Returns: number[] }
      ommaviy_ustozlar: { Args: { p_slug?: string | null }; Returns: import('./ustoz-profil').OmmaviyUstoz[] }
      lid_xato_belgila: { Args: { p_lid: string; p_sabab: string }; Returns: undefined }
      lid_xato_qaytar: { Args: { p_lid: string }; Returns: undefined }
      lid_xato_ochir: { Args: { p_lid: string }; Returns: undefined }
      lid_xatolar: { Args: Record<string, never>; Returns: { id: string; ism: string; telefon: string | null; sabab: string | null; xato_at: string | null; belgiladi: string; kiritilgan: string }[] }
      maosh_tolov_holati: { Args: { p_davr: string }; Returns: { tur: string; kim: string; ism: string; lavozim: string; hisob: number; avans: number; maosh: number; qoldi: number }[] }
      maosh_tolov_qosh: { Args: { p_tur: string; p_kim: string; p_davr: string; p_turi: string; p_summa: number; p_sana: string; p_izoh: string | null }; Returns: number }
      maosh_tolov_bekor: { Args: { p_id: number; p_sabab: string }; Returns: undefined }
      guruh_jadval_ozgartir: { Args: { p_group: string; p_kunlar: number[]; p_dan: string }; Returns: boolean }
      guruh_ustoz_tahrir: { Args: { p_group: string; p_nom: string; p_level: number | null }; Returns: undefined }
      ustoz_bosqich_qosh: { Args: { p_group: string; p_nom: string }; Returns: number }
      ustoz_bosqich_tahrir: { Args: { p_level: number; p_nom: string }; Returns: undefined }
      ustoz_bosqich_ochir: { Args: { p_level: number }; Returns: undefined }
      oquvchi_ochirish_tosiqlar: { Args: { p_student: string }; Returns: string[] }
      oquvchi_xato_ochir: { Args: { p_student: string; p_sabab: string }; Returns: undefined }
      oylik_natijalarim: { Args: Record<string, never>; Returns: import('@/components/oylik-natijalar').MeningOylikNatijam[] }
      // 0116 — ota-ona: bir nechta farzand
      oylik_natijalari_farzand: { Args: { p_student: string }; Returns: import('@/components/oylik-natijalar').MeningOylikNatijam[] }
      farzand_ustozi: { Args: { p_teacher: string }; Returns: { ism: string; telefon: string | null; telegram_user: string | null }[] }
      ota_ona_biriktir: { Args: { p_ota_ona: string; p_student: string }; Returns: undefined }
      ota_ona_uzish: { Args: { p_student: string }; Returns: undefined }
      // 0117 — sinov darsidagi farzand
      ota_ona_lidlarim: { Args: Record<string, never>; Returns: { id: string; ism: string; holat: string }[] }
      ota_ona_lid_kabinet: { Args: { p_lead: string }; Returns: unknown }
      ota_ona_lid_biriktir: { Args: { p_ota_ona: string; p_lead: string }; Returns: undefined }
      ota_ona_lid_uzish: { Args: { p_lead: string }; Returns: undefined }
      market_buyurtma_farzand: { Args: { p_student: string; p_reward: string; p_soni?: number }; Returns: string }
      oylik_xabar_manzil: { Args: { p_natija: string }; Returns: unknown }
      woblr_leaderboard: {
        Args: { p_group?: string | null; p_davr?: string | null; p_fan?: string | null }
        Returns: LeaderboardRow[]
      }
      keyingi_darslar: {
        Args: { p_student: string; p_soni?: number }
        Returns: KeyingiDars[]
      }
      create_monthly_invoices: { Args: { p_davr?: string }; Returns: number }
      generate_lessons: {
        Args: { p_group: string; p_from: string; p_to: string }
        Returns: number
      }
      davomat_saqla: {
        Args: {
          p_group: string
          p_sana: string
          p_belgilar: Record<string, AttendanceStatus>
          p_ballar?: Record<string, number>
          p_mavzu?: string | null
        }
        Returns: DavomatNatija
      }
      dars_kunimi: { Args: { p_kun: DayType; p_sana: string }; Returns: boolean }
      guruh_dars_kunimi: { Args: { p_kunlar: number[]; p_sana: string }; Returns: boolean }
      dam_kunimi: { Args: { p_sana: string }; Returns: boolean }
      kunlik_band: { Args: { p_kun: string }; Returns: boolean }
      market_buyurtma: { Args: { p_reward: string; p_soni?: number }; Returns: string }
      market_bozor_xarid: { Args: { p_nom: string; p_ball: number }; Returns: string }
      market_berildi: { Args: { p_kod: string }; Returns: undefined }
      kitob_qoldiq: {
        Args: Record<string, never>
        Returns: { kitob_id: string; nom: string; subject_id: string | null; holat: 'faol' | 'arxiv'; izoh: string | null; kelgan: number; tuzatish: number; berilgan: number; qaytarilgan: number; band: number; omborda: number; bosh: number }[]
      }
      kitob_sanoq: { Args: { p_kitob: string; p_omborda: number; p_sabab: string }; Returns: number }
      kitob_kirim_tahrir: { Args: { p_kirim: string; p_soni: number; p_sana: string | null; p_izoh: string | null }; Returns: undefined }
      kitob_kirim_bekor: { Args: { p_kirim: string; p_sabab: string }; Returns: undefined }
      kitob_taklif_yubor: { Args: { p_nom: string; p_fan: string; p_soni: number; p_sabab: string; p_rasm: string; p_havola: string | null }; Returns: string }
      kitob_taklif_tahrir: { Args: { p_id: string; p_nom: string; p_fan: string; p_soni: number; p_sabab: string; p_rasm: string | null; p_havola: string | null }; Returns: undefined }
      kitob_taklif_bekor: { Args: { p_id: string; p_sabab: string | null }; Returns: undefined }
      kitob_taklif_holat: { Args: { p_idlar: string[]; p_holat: string; p_javob: string | null }; Returns: { soni: number; tg: { chat: number; sarlavha: string; matn?: string; havola?: string }[] } }
      kitob_taklif_keldi: {
        Args: { p_idlar: string[]; p_kitob: string | null; p_nom: string | null; p_fan: string | null; p_rasm: string | null; p_kirim_soni: number | null; p_kirim_sana: string | null; p_javob: string | null }
        Returns: { soni: number; kitob_id: string; tg: { chat: number; sarlavha: string; matn?: string; havola?: string }[] }
      }
      kitob_buyurtma_ozgartir: { Args: { p_kod: string; p_oquvchilar: string[] }; Returns: undefined }
      kitob_qaytar: { Args: { p_kod: string; p_oquvchilar: string[] | null; p_sabab: string }; Returns: number }
      kitob_takroriy: { Args: { p_kitob: string; p_oquvchilar: string[] }; Returns: { student_id: string; kod: string; holat: string; sana: string }[] }
      kitob_hisobot: { Args: { p_dan: string; p_gacha: string }; Returns: { kitob_id: string; nom: string; holat: string; kelgan: number; tuzatish: number; berilgan: number; qaytarilgan: number }[] }
      kitob_berilganlar: {
        Args: { p_dan: string; p_gacha: string }
        Returns: { student_id: string; fish: string | null; kitob: string; kod: string; ustoz: string | null; guruh: string | null; berildi_vaqt: string; holat: string; sabab: string | null }[]
      }
      kitob_buyurtma: { Args: { p_kitob: string; p_group: string; p_oquvchilar: string[] }; Returns: string }
      kitob_berildi: { Args: { p_kod: string }; Returns: undefined }
      kitob_bekor: { Args: { p_kod: string; p_sabab: string }; Returns: undefined }
      market_bekor: { Args: { p_kod: string; p_sabab?: string | null }; Returns: undefined }
      market_keldi: { Args: { p_kod: string }; Returns: string }
      market_mahsulot_ochir: { Args: { p_reward: string }; Returns: { student_id: string; kod: string }[] }
      xona_band_guruh: { Args: { p_xona: number; p_kunlar: number[]; p_bosh: string; p_tugash: string; p_group?: string | null }; Returns: string | null }
      market_ombor_belgila: { Args: { p_reward: string; p_jami: number }; Returns: number }
      market_mahsulot_keldi: {
        Args: { p_reward: string; p_sotuvga?: boolean }
        Returns: { student_id: string; kod: string }[]
      }
      davomat_belgila: {
        Args: { p_group: string; p_sana: string; p_belgilar: Record<string, AttendanceStatus | null> }
        Returns: number
      }
      jurnal_probniylar: {
        Args: { p_group: string; p_dan: string; p_gacha: string }
        Returns: { lead_id: string; ism: string; dan: string; belgilar: Record<string, AttendanceStatus> }[]
      }
      guruh_almashtir: {
        Args: { p_enrollment: string; p_group: string; p_sana: string }
        Returns: { eski: string; yangi: string; tolovlar: number; davomat: number; davomat_qoldi: number; woblar: number }
      }
      sinov_guruh_almashtir: { Args: { p_lead: string; p_group: string; p_sana: string }; Returns: { ochirildi: number } }
      qoshilgan_sana_ozgartir: {
        Args: { p_enrollment: string; p_sana: string }
        Returns: { olindi: number; qoshildi: number }
      }
      probniy_woblar_ber: { Args: { p_group: string; p_lead: string; p_ball: number }; Returns: number }
      jurnal_probniy_woblar: {
        Args: { p_group: string; p_sana: string }
        Returns: { lead_id: string; bugun: number; jami: number }[]
      }
      probniy_belgila: {
        Args: { p_group: string; p_sana: string; p_lead: string; p_holat: AttendanceStatus | null }
        Returns: undefined
      }
      vip_ozgartir: { Args: { p_enrollment: string; p_vip: boolean; p_dan?: string | null }; Returns: number }
      oquvchi_arxivla: { Args: { p_student: string; p_sana?: string | null; p_sabab?: string | null; p_turi?: string | null }; Returns: number }
      ketish_sababi_belgila: { Args: { p_student: string; p_turi: string; p_izoh?: string | null }; Returns: undefined }
      fan_arxivla: { Args: { p_enrollment: string; p_sana?: string | null; p_turi: string; p_izoh?: string | null }; Returns: 'fan' | 'oquvchi' }
      fan_ketish_sababi_belgila: { Args: { p_enrollment: string; p_turi: string; p_izoh?: string | null }; Returns: undefined }
      // 0138 — reyting sozlamalari, ketish sababi, testni qayta topshirish
      reyting_sozlama: { Args: Record<string, never>; Returns: import('./reyting').ReytingSozlama }
      reyting_sozlama_saqla: { Args: { p_qiymat: import('./reyting').ReytingSozlama }; Returns: import('./reyting').ReytingSozlama }
      ketish_sabab_bogliq: { Args: { p_kalit: string; p_bogliq: boolean }; Returns: undefined }
      oylik_qayta_ruxsat: { Args: { p_natija: string; p_sabab: string }; Returns: undefined }
      // 0139–0141 — o'quvchi va ustoz reytingi
      reyting_hisobla: { Args: { p_tur: string; p_sana?: string | null }; Returns: number }
      reyting_davrlari: { Args: { p_tur?: string | null }; Returns: import('./reyting').ReytingDavr[] }
      reyting_guruh: { Args: { p_davr: number; p_group: string; p_student?: string | null }; Returns: import('./reyting').GuruhReytingQatori[] }
      reyting_fan: { Args: { p_davr: number; p_fan: string; p_student?: string | null }; Returns: import('./reyting').FanReytingQatori[] }
      reyting_tarixim: { Args: { p_student?: string | null }; Returns: import('./reyting').ReytingTarixQatori[] }
      reyting_ochiqmi: { Args: Record<string, never>; Returns: boolean }
      reyting_ustozlar: { Args: { p_davr: number }; Returns: import('./reyting').UstozReytingQatori[] }
      reyting_ustoz_tarixi: { Args: { p_teacher: string }; Returns: import('./reyting').UstozTarixQatori[] }
      ketish_tahlili: { Args: { p_dan: string; p_gacha: string }; Returns: import('./ketish').KetishTahlili }
      kunlik_qoshimcha: { Args: { p_kun: string }; Returns: Record<string, unknown> }
      ertangi_maslahat: { Args: { p_kun: string }; Returns: Record<string, unknown> }
      sheets_muzlatilganmi: { Args: Record<string, never>; Returns: boolean }
      sheets_muzlat: { Args: { p_muzlat: boolean }; Returns: boolean }
      oquvchi_arxivdan: { Args: { p_student: string }; Returns: undefined }
      oquvchi_qaytar: { Args: { p_student: string; p_group?: string | null; p_sana?: string | null; p_chegirma?: Record<string, unknown>; p_shu_oy?: number | null }; Returns: string | null }
      fan_qayta: { Args: { p_enrollment: string; p_group: string; p_sana?: string | null; p_chegirma?: Record<string, unknown>; p_shu_oy?: number | null; p_izoh?: string | null }; Returns: string }
      tuzatish_tahrir: { Args: { p_id: number; p_summa: number; p_sabab: string }; Returns: undefined }
      yozilish_oylari: {
        Args: { p_student: string }
        Returns: { enrollment_id: string; davr: string; narx: number; chegirma: number; tuzatish: number; kerak: number; tolangan: number; holat: string }[]
      }
      keyingi_oylar: { Args: { p_student: string }; Returns: { enrollment_id: string; summa: number | null }[] }
      oylik_moliya: {
        Args: { p_davr: string }
        Returns: { davr: string; tushum: number; xarajat: number; foyda: number; toifalar: { toifa: string; summa: number; soni: number }[] }
      }
      ustoz_maosh: { Args: { p_davr: string }; Returns: UstozMaosh[] }
      ustoz_maosh_tafsilot: { Args: { p_davr: string; p_ustoz: string }; Returns: MaoshTafsilot[] }
      maosh_tasdiqla: { Args: { p_davr: string }; Returns: number }
      xodim_maosh: { Args: { p_davr: string }; Returns: XodimMaosh[] }
      nazorat_yig: { Args: Record<string, never>; Returns: number }
      mening_zamenalarim: {
        Args: Record<string, never>
        Returns: { sana: string; group_id: string; guruh: string; boshlanish: string; tugash: string; kimning_orniga: string | null; sabab: string | null }[]
      }
      dars_kam_tekshir: { Args: Record<string, never>; Returns: number }
      kochirish_takliflari: { Args: { p_group: string; p_davr: string }; Returns: { eski: string; taklif: string | null; sabab: string | null }[] }
      kochirish_taklifini_yop: { Args: { p_group: string; p_sana: string }; Returns: undefined }
      probniy_kabinet: { Args: Record<string, never>; Returns: Record<string, unknown> | null }
      probniy_kabinet_lid: { Args: { p_lead: string }; Returns: Record<string, unknown> | null }
      probniy_yozilmoqchi_lid: { Args: { p_lead: string }; Returns: { ism: string; telefon: string; guruh: string | null } }
      probniy_yozilmoqchi: { Args: Record<string, never>; Returns: { ism: string; telefon: string; guruh: string | null } }
      nazorat_direktorga: { Args: Record<string, never>; Returns: boolean }
      nazorat_direktorga_ozgartir: { Args: { p_yoq: boolean }; Returns: boolean }
      nazorat_chatlar: { Args: { p_teacher: string | null; p_profile: string | null }; Returns: number[] }
      davomat_eslatma_nomzodlar: {
        Args: Record<string, never>
        Returns: {
          group_id: string; nom: string; teacher_id: string; profile_id: string | null
          boshlanish: string | null; tugash: string; jami: number; belgilangan: number; yuborilgan: number[]
        }[]
      }
      ogohlantir: { Args: { p_hodisa: number | null; p_teacher: string | null; p_profile: string | null; p_matn: string }; Returns: number }
      nazorat_jarima: { Args: { p_teacher: string | null; p_profile: string | null; p_summa: number; p_sabab: string }; Returns: number }
      maosh_qayta_och: { Args: { p_davr: string; p_sabab: string }; Returns: number }
      dars_kochir: { Args: { p_group: string; p_eski: string; p_yangi: string | null; p_sabab?: string | null }; Returns: string | null }
      zamena_belgila: {
        Args: { p_group: string; p_sana: string; p_ustoz: string | null; p_sabab?: string | null }
        Returns: string | null
      }
      takroriy_oquvchilar: { Args: Record<string, never>; Returns: TakroriyJuft[] }
      oquvchi_birlashtir: {
        Args: { p_asosiy: string; p_ikkinchi: string }
        Returns: { asosiy: string; ikkinchi: string; qatnashuv: number; tolov: number; davomat: number; davomat_qoldi: number }
      }
      keyingi_oy_summasi: { Args: { p_enrollment: string; p_davr?: string | null }; Returns: number }
      tuzatish_qosh: {
        Args: { p_enrollment: string; p_davr: string; p_summa: number; p_sabab: string }
        Returns: number
      }
      tuzatish_bekor: { Args: { p_id: number; p_sabab?: string | null }; Returns: undefined }
      tuzatish_oyna: { Args: { p_enrollment: string; p_davr: string }; Returns: unknown }
      tuzatish_darslar_qosh: {
        Args: {
          p_enrollment: string; p_davr: string; p_darslar: string[]; p_izoh?: string | null
          p_qaytarish?: 'keyingi_oy' | 'naqd'; p_tekshirdim?: boolean
        }
        Returns: unknown
      }
      muzlatish_qosh: {
        Args: { p_enrollment: string; p_dan: string; p_gacha: string; p_sabab: string; p_izoh?: string | null }
        Returns: number
      }
      muzlatish_tugat: { Args: { p_id: number; p_qaytdi: string | null }; Returns: undefined }
      muzlatish_bekor: { Args: { p_id: number; p_sabab?: string | null }; Returns: undefined }
      muzlatish_qayta_hisob: { Args: { p_id?: number | null }; Returns: number }
      tuzatish_maosh_qaror: { Args: { p_id: number; p_qaror: 'keyingi_oy' | 'otkazish' }; Returns: number }
      maosh_ayirmalar: { Args: { p_davr: string; p_ustoz?: string | null }; Returns: MaoshAyirma[] }
      tuzatish_korinadimi: { Args: { p_kim: 'ota_ona' | 'ustoz' }; Returns: boolean }
      woblar_ber: { Args: { p_group: string; p_student: string; p_ball: number }; Returns: number }
      keyingi_id: { Args: { p_jadval: string; p_prefiks: string; p_uzunlik?: number }; Returns: string }
      oquvchi_qosh: { Args: { p: Record<string, unknown> }; Returns: string }
      guruhga_biriktir: {
        Args: { p_student: string; p_group: string; p_boshlandi?: string | null; p_chegirma?: Record<string, unknown> }
        Returns: string
      }
      guruhdan_chiqar: { Args: { p_enrollment: string; p_sana?: string | null }; Returns: string }
      yozilish_hisoblari: { Args: { p_enrollment: string }; Returns: number }
      probniy_doimiy: { Args: { p_lead: string; p_boshlandi?: string | null }; Returns: string }
      tushum_hisobot: { Args: { p_dan: string; p_gacha: string }; Returns: Hisobot }
      hisobot_grafik: { Args: { p_dan: string; p_gacha: string }; Returns: HisobotGrafik }
      hisobot_moliya: { Args: { p_oylar?: number }; Returns: HisobotMoliya }
      /** 0103 — moliya raqamining qatorlari (manba havolasi) */
      hisob_tafsilot: { Args: { p_davr: string }; Returns: Record<string, unknown>[] }
      keyingi_oy_tafsilot: { Args: Record<string, never>; Returns: Record<string, unknown>[] }
      hisobot_royxat: { Args: { p_tur: string; p_davr?: string | null; p_kim?: string | null; p_dan?: string | null; p_gacha?: string | null }; Returns: Record<string, unknown>[] }
      hisobot_oquvchilar: { Args: { p_oylar?: number }; Returns: HisobotOquvchilar }
      hisobot_ortacha_tolov: { Args: { p_oylar?: number }; Returns: HisobotOrtacha }
      hisobot_ilova: { Args: Record<string, never>; Returns: HisobotIlova }
      ilova_belgi: { Args: { p_qurilma: string; p_platforma: string }; Returns: boolean }
      profil_belgi: { Args: Record<string, never>; Returns: boolean }
      ulanishlar_holati: { Args: Record<string, never>; Returns: unknown[] }
      hisobot_ustozlar: { Args: { p_dan: string; p_gacha: string }; Returns: HisobotUstoz[] }
      hisobot_davomat: { Args: { p_dan: string; p_gacha: string }; Returns: HisobotDavomat }
      ustoz_woblar_limiti: { Args: { p_ustoz?: string | null; p_davr?: string | null }; Returns: import('./woblar-chegara').WoblarLimiti | null }
      chegirma_ozgartir: { Args: { p_enrollment: string; p: Record<string, unknown> }; Returns: number }
      telegram_token_ol: { Args: Record<string, never>; Returns: string }
      telegram_ula_token: { Args: { p_token: string; p_chat: number; p_tg_ism: string }; Returns: UlanishNatija[] }
      telegram_ula_telefon: { Args: { p_tel: string; p_chat: number; p_tg_ism: string }; Returns: UlanishNatija[] }
      telegram_ula_qator: {
        Args: {
          p_chat: number; p_kim: TelegramKim; p_student: string | null; p_teacher: string | null
          p_profile: string | null; p_tel: string | null; p_tg_ism: string
        }
        Returns: undefined
      }
      telegram_bloklagan: { Args: { p_chat: number }; Returns: undefined }
      elon_oluvchilar: { Args: { p_kimga: TelegramKim[]; p_filtr?: ElonFiltr }; Returns: ElonOluvchi[] }
      bildirishnoma_belgila: { Args: { p_id: number; p_yopildi?: boolean }; Returns: undefined }
      // Web Push (0055)
      push_obuna: { Args: { p_endpoint: string; p_p256dh: string; p_auth: string; p_qurilma: string | null }; Returns: undefined }
      push_ochir: { Args: { p_endpoint: string }; Returns: undefined }
      push_oluvchilar: { Args: { p_bildirishnoma: number }; Returns: { endpoint: string; p256dh: string; auth: string }[] }
      push_eskirgan: { Args: { p_endpoint: string }; Returns: undefined }
      // 0072 — Telegram taklif havolasi va ulanish holati
      telegram_taklif_ol: { Args: { p_student: string; p_kim: 'oquvchi' | 'ota_ona' }; Returns: string }
      telegram_holati: { Args: Record<string, never>; Returns: unknown[] }
      // 0071 — woblar xabari va tarixi
      woblr_xabar_manzil: { Args: { p_student: string }; Returns: unknown }
      woblr_xabar_tg_saqla: { Args: { p_student: string; p_chat: number; p_msg: number }; Returns: undefined }
      woblr_push_eskirgan: { Args: { p_student: string; p_endpoint: string }; Returns: undefined }
      woblr_tarix: {
        Args: { p_dan?: string | null; p_gacha?: string | null; p_bergan?: string | null; p_student?: string | null; p_group?: string | null; p_limit?: number }
        Returns: WoblrTarixQatori[]
      }
      sorovnomaga_javob: { Args: { p_id: number; p_variantlar: number[] }; Returns: undefined }
      sorovnoma_natija: { Args: { p_id: number }; Returns: { variant_id: number; matn: string; ovoz: number; jami: number }[] }
      bildirishnoma_statistika: { Args: Record<string, never>; Returns: { bildirishnoma_id: number; korgan: number; yopgan: number; javob_bergan: number }[] }
      mening_bildirishnomalarim: { Args: Record<string, never>; Returns: unknown }
      lid_boglanildi: {
        Args: { p_lead: string; p_keyingi?: string | null; p_izoh?: string | null }
        Returns: undefined
      }
      rate_limit_hit: {
        Args: { p_bucket: string; p_kalit: string; p_limit: number; p_oyna_sek: number }
        Returns: boolean
      }
    }
    Enums: {
      user_role: UserRole
      account_status: AccountStatus
      student_status: StudentStatus
      group_status: GroupStatus
      day_type: DayType
      enrollment_status: EnrollmentStatus
      attendance_status: AttendanceStatus
      payment_method: PaymentMethod
      invoice_status: InvoiceStatus
      lead_status: LeadStatus
      salary_type: SalaryType
      vazifa_turi: VazifaTuri
      vazifa_holat: VazifaHolat
      vazifa_muhimlik: VazifaMuhimlik
    }
    CompositeTypes: Record<string, never>
  }
}

/** Muzlatish (0149) */
export type MuzlatishQator = {
  id: number; enrollment_id: string; student_id: string; group_id: string
  dan: string; gacha: string; sabab: string; izoh: string | null
  bekor: boolean; bekor_sabab: string | null; xato: string | null
  kiritdi: string | null; created_at: string; updated_at: string
}
