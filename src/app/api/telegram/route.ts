import { NextResponse, after, type NextRequest } from 'next/server'
import { createAdminClient } from '@/lib/supabase/admin'
import { tg, html, xabar, HISOBOT_GURUH, type Tugma } from '@/lib/telegram'
import { pul, sana, vaqt, davrNomi, bugunToshkent } from '@/lib/format'
import { saytManzil } from '@/lib/markaz'
import { kunlikHisobotMatn } from '@/lib/kunlik-hisobot'
import { guruhBuyrugiMatn, xabarBolaklari } from '@/lib/baza-buyruqlar'
import type { TelegramKim } from '@/lib/types'

/**
 * @WBAlcBot webhook'i. Telegram → shu manzil → baza (Sheets emas).
 *
 * ── NEGA BU YERDA service_role ──
 * Telegram so'rovida sayt sessiyasi yo'q, ya'ni RLS "kim" ekanini
 * bilmaydi. Shuning uchun huquq SHU FAYLDA tekshiriladi: har amal
 * oldidan chat qaysi o'quvchi/ustoz/xodimga ulangani telegram_ulanish
 * dan olinadi va so'rov o'sha ID bilan cheklanadi. Tugma ma'lumotiga
 * (callback_data) ishonilmaydi — uni o'zgartirib yuborish mumkin.
 *
 * Kirish: Telegram setWebhook'dagi secret_token sarlavhasi bilan.
 * Javob doim 200 — aks holda Telegram xabarni qayta-qayta yuboradi.
 */

export const dynamic = 'force-dynamic'

type TgUser = { id: number; first_name?: string; last_name?: string; username?: string }
type TgMessage = {
  message_id: number
  chat: { id: number; type: string }
  from?: TgUser
  text?: string
  contact?: { phone_number: string; user_id?: number }
}
type TgUpdate = {
  message?: TgMessage
  callback_query?: { id: string; from: TgUser; data?: string; message?: TgMessage }
}
/** 0102 — probniy (sinov darsidagi lid) faqat botda; e'lonlar ro'yxatiga kirmaydi */
type BotKim = TelegramKim | 'probniy'
type Ulanish = { kim: BotKim; student_id: string | null; teacher_id: string | null; profile_id: string | null; lead_id: string | null; ism: string }

export async function POST(req: NextRequest) {
  const sir = process.env.TELEGRAM_WEBHOOK_SECRET
  if (!sir || req.headers.get('x-telegram-bot-api-secret-token') !== sir) {
    return new NextResponse('ruxsat yo‘q', { status: 401 })
  }
  const xom = await req.text()
  let update: TgUpdate | null = null
  try { update = JSON.parse(xom) as TgUpdate } catch { update = null }

  /* "WBA Hisobot" guruhidagi buyruqlar — sayt bazasidan (lib/baza-buyruqlar.ts) */
  if (update?.message && guruhBuyrugimi(update.message)) {
    const m = update.message
    after(async () => {
      try {
        const javob = await guruhBuyrugiMatn(m.text ?? '')
        for (const bolak of javob ? xabarBolaklari(javob) : []) {
          const r = await xabar(m.chat.id, bolak)
          if (!r.ok) throw new Error(r.description)
        }
      } catch (e) {
        console.error('[telegram] guruh buyrug‘i', e)
        await xabar(m.chat.id, 'Hisobotni tuzib bo‘lmadi — sayt jurnalini tekshiring.')
      }
    })
    return NextResponse.json({ ok: true })
  }
  const boshi = Date.now()
  const turi = update?.message ? (update.message.contact ? 'kontakt' : (update.message.text ?? '').split(' ')[0] || 'xabar') : update?.callback_query ? `tugma ${update.callback_query.data?.split('|')[0]}` : 'boshqa'
  try {
    if (update?.message) await xabarniIshla(update.message)
    else if (update?.callback_query) await tugmaniIshla(update.callback_query)
  } catch (e) {
    console.error('[telegram] istisno', turi, e)
  }
  console.log('[telegram]', turi, `${Date.now() - boshi}ms`)
  return NextResponse.json({ ok: true })
}

/* ------------------------------------------------------------------ */

/** Hisobot guruhi buyrug'i (/hisobot_bugun, /tushum, /qarzdorlar …) */
function guruhBuyrugimi(m: TgMessage) {
  return String(m.chat.id) === HISOBOT_GURUH && (m.text ?? '').trim().startsWith('/')
}

const db = () => createAdminClient()

/** Baza xatosi jimgina "topilmadi" bo'lib ketmasin — jurnalga va odamga */
const TEXNIK = 'Texnik xatolik yuz berdi. Birozdan keyin qayta urinib ko‘ring.'
function bazaXato(joy: string, e: { message: string } | null) {
  if (e) console.error('[telegram] baza', joy, e.message)
  return Boolean(e)
}
const ism = (u?: TgUser) => [u?.first_name, u?.last_name].filter(Boolean).join(' ') || u?.username || 'Telegram'

const KIM_NOMI: Record<BotKim, string> = {
  oquvchi: 'o‘quvchi',
  ota_ona: 'ota-ona',
  ustoz: 'ustoz',
  xodim: 'xodim',
  probniy: 'sinov darsi',
}

async function ulanishlar(chat: number): Promise<Ulanish[]> {
  const { data, error } = await db()
    .from('telegram_ulanish')
    .select('kim, student_id, teacher_id, profile_id, lead_id, students(fish), teachers(ism), profiles(ism), leads(ism)')
    .eq('chat_id', chat)
    .eq('holat', 'faol')
  bazaXato('ulanishlar', error)
  type Q = Omit<Ulanish, 'ism'> & {
    students: { fish: string } | null; teachers: { ism: string } | null; profiles: { ism: string } | null; leads: { ism: string } | null
  }
  return ((data ?? []) as unknown as Q[]).map((u) => ({
    kim: u.kim,
    student_id: u.student_id,
    teacher_id: u.teacher_id,
    profile_id: u.profile_id,
    lead_id: u.lead_id,
    ism: u.students?.fish ?? u.teachers?.ism ?? u.profiles?.ism ?? u.leads?.ism ?? '—',
  }))
}

function kontaktSorash(chat: number, matn: string) {
  return tg('sendMessage', {
    chat_id: chat,
    text: matn,
    parse_mode: 'HTML',
    reply_markup: {
      keyboard: [[{ text: 'Telefon raqamimni yuborish', request_contact: true }]],
      resize_keyboard: true,
      one_time_keyboard: true,
    },
  })
}

const SALOM =
  '<b>World Bridge Academy</b> botiga xush kelibsiz.\n\n' +
  'Qarz, darslar, davomat va markaz e’lonlarini shu yerda olasiz. ' +
  'Ulanish uchun pastdagi tugma bilan telefon raqamingizni yuboring — ' +
  'u markazdagi o‘quvchi, ota-ona, ustoz yoki sinov darsiga yozilganlar raqami bilan solishtiriladi.'

/* ------------------------------------------------------------------ */
/*  Xabarlar                                                            */
/* ------------------------------------------------------------------ */

async function xabarniIshla(m: TgMessage) {
  if (m.chat.type !== 'private') return // guruhdagi yozishmalarga javob bermaymiz
  const chat = m.chat.id
  const matn = (m.text ?? '').trim()

  // Telefon raqami (kontakt)
  if (m.contact) {
    if (!m.from || m.contact.user_id !== m.from.id) {
      await kontaktSorash(chat, 'Faqat <b>o‘zingizning</b> raqamingizni yuboring — pastdagi tugma orqali.')
      return
    }
    const { data, error } = await db().rpc('telegram_ula_telefon', { p_tel: m.contact.phone_number, p_chat: chat, p_tg_ism: ism(m.from) })
    if (bazaXato('ula_telefon', error)) {
      await xabar(chat, TEXNIK)
      return
    }
    const topildi = data ?? []
    if (!topildi.length) {
      await tg('sendMessage', {
        chat_id: chat,
        parse_mode: 'HTML',
        text:
          'Bu raqam markaz bazasida topilmadi.\n\n' +
          'Qabulxonaga raqamingizni to‘g‘ri yozib qo‘yishni ayting yoki saytdagi ' +
          '<b>Profil → Telegramga ulash</b> tugmasidan foydalaning.',
        reply_markup: { remove_keyboard: true },
      })
      return
    }
    await tg('sendMessage', {
      chat_id: chat,
      parse_mode: 'HTML',
      text: 'Ulandingiz:\n' + topildi.map((t) => `• ${html(t.ism)} — ${KIM_NOMI[t.kim]}`).join('\n'),
      reply_markup: { remove_keyboard: true },
    })
    await menyu(chat)
    return
  }

  // 0133 — tadbirga ro'yxat: guruhdagi "Kela olaman" tugmasidan (t.me/<bot>?start=tadbir_<kod>)
  const tadbirStart = matn.match(/^\/start\s+tadbir_([a-z0-9]+)$/)
  if (tadbirStart && m.from) return tadbirBoshla(chat, m.from, tadbirStart[1])
  if (m.from && matn && !matn.startsWith('/') && (await tadbirDavom(chat, m.from.id, matn))) return

  // /start <token> — saytdagi "Telegramga ulash" tugmasidan
  const start = matn.match(/^\/start(?:\s+([a-f0-9]{32}))?$/)
  if (start?.[1]) {
    const { data, error } = await db().rpc('telegram_ula_token', { p_token: start[1], p_chat: chat, p_tg_ism: ism(m.from) })
    if (bazaXato('ula_token', error)) {
      await xabar(chat, TEXNIK)
      return
    }
    if (!data?.length) {
      await xabar(chat, 'Havola eskirgan yoki ishlatilgan. Saytda <b>Profil → Telegramga ulash</b> ni qayta bosing.')
      return
    }
    await xabar(chat, 'Ulandingiz:\n' + data.map((t) => `• ${html(t.ism)} — ${KIM_NOMI[t.kim]}`).join('\n'))
    await menyu(chat)
    return
  }

  const bor = await ulanishlar(chat)
  if (bor.length) {
    await menyu(chat, bor)
    return
  }

  // Ustozning Telegram ID'si bazada bo'lsa (eski botdan) — raqamsiz ulanadi
  if (m.from) {
    const { data: ustoz, error } = await db().from('teachers').select('id').eq('telegram_id', m.from.id).eq('holat', 'faol')
    bazaXato('ustoz telegram_id', error)
    if (ustoz?.length) {
      for (const u of ustoz) {
        await db().rpc('telegram_ula_qator', {
          p_chat: chat, p_kim: 'ustoz', p_student: null, p_teacher: u.id, p_profile: null, p_tel: null, p_tg_ism: ism(m.from),
        })
      }
      await menyu(chat)
      return
    }
  }

  await kontaktSorash(chat, SALOM)
}

/* ------------------------------------------------------------------ */
/*  Menyu                                                               */
/* ------------------------------------------------------------------ */

async function menyu(chat: number, bor?: Ulanish[]) {
  const u = bor ?? (await ulanishlar(chat))
  if (!u.length) {
    await kontaktSorash(chat, SALOM)
    return
  }
  const qatorlar: Tugma[][] = []
  const oquvchilar = u.filter((x) => (x.kim === 'oquvchi' || x.kim === 'ota_ona') && x.student_id)
  const kop = new Set(oquvchilar.map((x) => x.student_id)).size > 1
  const korilgan = new Set<string>()
  for (const o of oquvchilar) {
    if (korilgan.has(o.student_id!)) continue
    korilgan.add(o.student_id!)
    const nom = kop ? ` · ${o.ism.split(' ')[0]}` : ''
    qatorlar.push(
      [{ text: `Qarz${nom}`, callback_data: `q|${o.student_id}` }, { text: `Darslar${nom}`, callback_data: `d|${o.student_id}` }],
      [{ text: `Davomat${nom}`, callback_data: `v|${o.student_id}` }, { text: `Woblar${nom}`, callback_data: `w|${o.student_id}` }],
    )
  }
  // 0102 — sinov darsidagi (probniy): kabinet ma'lumoti va "Guruhga yozilmoqchiman"
  if (u.some((x) => x.kim === 'probniy')) {
    qatorlar.push([{ text: 'Sinov darslarim', callback_data: 'p' }], [{ text: 'Guruhga yozilmoqchiman', callback_data: 'y' }])
  }
  if (u.some((x) => x.kim === 'ustoz')) qatorlar.push([{ text: 'Bugungi darslarim', callback_data: 'b' }])
  if (u.some((x) => x.kim === 'xodim')) {
    qatorlar.push([{ text: 'Bugungi hisobot', callback_data: 'h' }, { text: 'Qarzdorlar', callback_data: 'x' }])
  }
  qatorlar.push([{ text: 'Saytni ochish', url: `${saytManzil()}/crm` }])

  const kimlar = [...new Set(u.map((x) => `${html(x.ism)} (${KIM_NOMI[x.kim]})`))].join(', ')
  await xabar(chat, `<b>Menyu</b>\n${kimlar}`, qatorlar)
}

/* ------------------------------------------------------------------ */
/*  Tugmalar                                                            */
/* ------------------------------------------------------------------ */

async function tugmaniIshla(cq: NonNullable<TgUpdate['callback_query']>) {
  await tg('answerCallbackQuery', { callback_query_id: cq.id })
  const chat = cq.message?.chat.id
  if (!chat || cq.message?.chat.type !== 'private') return

  // 0133 — tadbir: mehmon soni / qayta yozilish (cq.from.id bo'yicha, boshqa birovning qatoriga tegmaydi)
  const [amal0, kod0, son0] = (cq.data ?? '').split('|')
  if (amal0 === 'tm') return tadbirMehmon(chat, cq.from, kod0, Number(son0))
  if (amal0 === 'tq') return tadbirBoshla(chat, cq.from, kod0, true)

  const u = await ulanishlar(chat)
  const [amal, nishon] = (cq.data ?? '').split('|')

  // O'quvchi ma'lumoti — faqat shu chatga ulangan o'quvchi bo'lsa
  if ('qdvw'.includes(amal) && amal.length === 1) {
    const o = u.find((x) => x.student_id === nishon && (x.kim === 'oquvchi' || x.kim === 'ota_ona'))
    if (!o) return menyu(chat, u)
    if (amal === 'q') return qarz(chat, o)
    if (amal === 'd') return darslar(chat, o)
    if (amal === 'v') return davomat(chat, o)
    return woblar(chat, o)
  }
  // Probniy — faqat shu chatga ulangan lid (tugma ma'lumotiga ishonilmaydi)
  const probniy = u.find((x) => x.kim === 'probniy' && x.lead_id)
  if (amal === 'p' && probniy) return probniyKabinet(chat, probniy)
  if (amal === 'y' && probniy) return probniyYozilmoqchi(chat, probniy)
  if (amal === 'b' && u.some((x) => x.kim === 'ustoz')) {
    return ustozBugun(chat, u.filter((x) => x.kim === 'ustoz').map((x) => x.teacher_id!))
  }
  if (amal === 'h' && u.some((x) => x.kim === 'xodim')) return hisobot(chat)
  if (amal === 'x' && u.some((x) => x.kim === 'xodim')) return qarzdorlar(chat)
  return menyu(chat, u)
}

const orqaga: Tugma[][] = [[{ text: '← Menyu', callback_data: 'm' }]]

/* ------------------------------------------------------------------ */
/*  Tadbirga ro'yxat (0133)                                             */
/* ------------------------------------------------------------------ */

/** Ochiq tadbirlar: kod → nom. Ro'yxatni yopish uchun shu yerdan olib tashlanadi. */
const TADBIRLAR: Record<string, string> = {
  yak22: '22-noyabr (yakshanba) WBA tadbiri',
}

async function tadbirBoshla(chat: number, u: TgUser, kod: string, qayta = false) {
  const nom = TADBIRLAR[kod]
  if (!nom) return xabar(chat, 'Bu tadbirga ro‘yxat yopilgan.')
  if (!qayta) {
    const { data: bor, error } = await db().from('tadbir_royxat').select('holat, ism, yosh, mehmon')
      .eq('tadbir', kod).eq('tg_id', u.id).maybeSingle()
    if (bazaXato('tadbir oqish', error)) return xabar(chat, TEXNIK)
    if (bor?.holat === 'tayyor') {
      return xabar(
        chat,
        `Siz <b>${html(nom)}</b> ro‘yxatidasiz:\n${html(bor.ism)}, ${bor.yosh} yosh` + (bor.mehmon ? `, +${bor.mehmon} kishi` : ''),
        [[{ text: 'Qayta yozish', callback_data: `tq|${kod}` }]],
      )
    }
  }
  const { error } = await db().from('tadbir_royxat').upsert(
    { tadbir: kod, tg_id: u.id, tg_ism: ism(u), tg_username: u.username ?? null, ism: null, yosh: null, mehmon: 0, holat: 'ism', updated_at: new Date().toISOString() },
    { onConflict: 'tadbir,tg_id' },
  )
  if (bazaXato('tadbir boshla', error)) return xabar(chat, TEXNIK)
  await xabar(chat, `<b>${html(nom)}</b>\n\nRo‘yxatdan o‘tish uchun <b>ism va familiyangizni</b> yozing:`)
}

/** Suhbat davomi (ism → yosh). Ochiq ro'yxat bo'lmasa false — xabar odatdagidek ishlanadi. */
async function tadbirDavom(chat: number, tgId: number, matn: string): Promise<boolean> {
  const { data: q, error } = await db().from('tadbir_royxat').select('id, tadbir, holat')
    .eq('tg_id', tgId).in('holat', ['ism', 'yosh', 'mehmon']).order('updated_at', { ascending: false }).limit(1).maybeSingle()
  if (bazaXato('tadbir davom', error) || !q || !TADBIRLAR[q.tadbir]) return false
  const yangila = (v: Record<string, unknown>) =>
    db().from('tadbir_royxat').update({ ...v, updated_at: new Date().toISOString() }).eq('id', q.id)

  if (q.holat === 'ism') {
    const ismFam = matn.replace(/\s+/g, ' ').trim()
    if (ismFam.length < 3 || ismFam.length > 80 || !/\p{L}/u.test(ismFam)) {
      await xabar(chat, 'Ism va familiyangizni harflar bilan yozing (masalan: <i>Ali Valiyev</i>):')
      return true
    }
    if (bazaXato('tadbir ism', (await yangila({ ism: ismFam, holat: 'yosh' })).error)) await xabar(chat, TEXNIK)
    else await xabar(chat, 'Yoshingiz nechada? Raqam bilan yozing:')
    return true
  }
  if (q.holat === 'yosh') {
    const yosh = Number(matn.replace(/\D/g, ''))
    if (!Number.isInteger(yosh) || yosh < 3 || yosh > 99) {
      await xabar(chat, 'Yoshingizni raqam bilan yozing (masalan: <i>12</i>):')
      return true
    }
    if (bazaXato('tadbir yosh', (await yangila({ yosh, holat: 'mehmon' })).error)) await xabar(chat, TEXNIK)
    else await mehmonSorash(chat, q.tadbir)
    return true
  }
  await mehmonSorash(chat, q.tadbir) // holat 'mehmon' — tugmani bosish kerak
  return true
}

function mehmonSorash(chat: number, kod: string) {
  return xabar(chat, 'Siz bilan yana nechta kishi keladi (do‘st, uka-singil)?', [
    [0, 1, 2, 3].map((n) => ({ text: n ? `+${n}` : 'Yolg‘iz o‘zim', callback_data: `tm|${kod}|${n}` })),
    [{ text: '+4 va undan ko‘p', callback_data: `tm|${kod}|4` }],
  ])
}

async function tadbirMehmon(chat: number, u: TgUser, kod: string, son: number) {
  const nom = TADBIRLAR[kod]
  if (!nom || !Number.isInteger(son) || son < 0 || son > 4) return
  const { data, error } = await db().from('tadbir_royxat')
    .update({ mehmon: son, holat: 'tayyor', updated_at: new Date().toISOString() })
    .eq('tadbir', kod).eq('tg_id', u.id).eq('holat', 'mehmon')
    .select('ism, yosh, tg_username').maybeSingle()
  if (bazaXato('tadbir mehmon', error)) return xabar(chat, TEXNIK)
  if (!data) return // takroriy bosish yoki eski tugma
  await xabar(chat, `Rahmat, <b>${html(data.ism)}</b>! Siz ro‘yxatga yozildingiz.\nYakshanba kuni kutib qolamiz!`)

  // Rahbariyatga (WBA Hisobot guruhi) — yangi yozilgan va jami son
  const { data: hammasi } = await db().from('tadbir_royxat').select('mehmon').eq('tadbir', kod).eq('holat', 'tayyor')
  const royxat = hammasi?.length ?? 0
  const jami = (hammasi ?? []).reduce((s, r) => s + 1 + (r.mehmon ?? 0), 0)
  await tg('sendMessage', {
    chat_id: HISOBOT_GURUH,
    parse_mode: 'HTML',
    text:
      `<b>${html(nom)}</b> — yangi ro‘yxat\n` +
      `${html(data.ism)}, ${data.yosh} yosh` + (son ? `, +${son === 4 ? '4 va ko‘p' : son} kishi` : '') +
      (data.tg_username ? ` (@${html(data.tg_username)})` : '') +
      `\n\nJami: <b>${jami}</b> kishi (${royxat} ta ro‘yxat)`,
  })
}

async function qarz(chat: number, o: Ulanish) {
  const davr = bugunToshkent().slice(0, 7)
  const [{ data: b }, { data: hisob }, { data: tolov }] = await Promise.all([
    db().from('v_student_balance').select('qarz').eq('student_id', o.student_id!).maybeSingle(),
    db().from('invoices').select('summa, chegirma, enrollments!inner(student_id, groups(nom))')
      .eq('davr', davr).neq('holat', 'bekor').eq('enrollments.student_id', o.student_id!),
    db().from('payments').select('sana, davr, summa').eq('student_id', o.student_id!).eq('bekor', false)
      .order('sana', { ascending: false }).limit(3),
  ])
  const q = Number(b?.qarz ?? 0)
  const qatorlar = [`<b>${html(o.ism)}</b>`]
  qatorlar.push(q > 0 ? `Qarz: <b>${pul(q)} so‘m</b>` : q < 0 ? `Oldindan to‘langan: <b>${pul(-q)} so‘m</b>` : 'Qarz yo‘q')
  type H = { summa: number; chegirma: number; enrollments: { groups: { nom: string } | null } | null }
  for (const h of (hisob ?? []) as unknown as H[]) {
    const ch = Number(h.chegirma) > 0 ? ` (chegirma −${pul(h.chegirma)})` : ''
    qatorlar.push(`${davrNomi(davr)} · ${html(h.enrollments?.groups?.nom ?? '')}: ${pul(h.summa)}${ch}`)
  }
  if (tolov?.length) {
    qatorlar.push('', 'Oxirgi to‘lovlar:')
    for (const t of tolov) qatorlar.push(`${sana(t.sana)} — ${pul(t.summa)} (${davrNomi(t.davr).toLowerCase()} uchun)`)
  }
  await xabar(chat, qatorlar.join('\n'), orqaga)
}

/** 0157 — guruhlar qaysi xonada: group_id → xona nomi */
async function xonaNomlari(guruhlar: string[]): Promise<Map<string, string>> {
  if (!guruhlar.length) return new Map()
  const { data } = await db().from('groups').select('id, xonalar(nom)').in('id', [...new Set(guruhlar)])
  return new Map(
    ((data ?? []) as unknown as { id: string; xonalar: { nom: string } | null }[])
      .filter((g) => g.xonalar)
      .map((g) => [g.id, g.xonalar!.nom]),
  )
}

async function darslar(chat: number, o: Ulanish) {
  const { data } = await db().rpc('keyingi_darslar', { p_student: o.student_id!, p_soni: 6 })
  const bugun = bugunToshkent()
  const xona = await xonaNomlari((data ?? []).map((d) => d.group_id))
  const royxat = (data ?? []).map(
    (d) =>
      `${d.sana === bugun ? '<b>bugun</b>' : sana(d.sana)} ${vaqt(d.boshlanish)}–${vaqt(d.tugash)} · ${html(d.nom)}${
        xona.get(d.group_id) ? ` · ${html(xona.get(d.group_id)!)} xonasi` : ''
      }`,
  )
  await xabar(chat, `<b>${html(o.ism)}</b> — keyingi darslar\n` + (royxat.join('\n') || 'Yaqin kunlarda dars yo‘q.'), orqaga)
}

async function davomat(chat: number, o: Ulanish) {
  // View'dan embed ishonchsiz (FK yo'q) — guruh nomlari alohida
  const { data } = await db().from('v_attendance_monthly').select('davr, group_id, darslar, kelgan, foiz')
    .eq('student_id', o.student_id!).order('davr', { ascending: false }).limit(4)
  const d = data ?? []
  const { data: g } = d.length
    ? await db().from('groups').select('id, nom').in('id', [...new Set(d.map((x) => x.group_id))])
    : { data: [] }
  const nomi = new Map((g ?? []).map((x) => [x.id, x.nom]))
  const royxat = d.map((x) => `${davrNomi(x.davr)} · ${html(nomi.get(x.group_id) ?? '')}: ${x.kelgan}/${x.darslar} — <b>${x.foiz}%</b>`)
  await xabar(chat, `<b>${html(o.ism)}</b> — davomat\n` + (royxat.join('\n') || 'Hali davomat belgilanmagan.'), orqaga)
}

async function woblar(chat: number, o: Ulanish) {
  const { data } = await db().from('v_woblr_balance').select('jami_ball, balans').eq('student_id', o.student_id!).maybeSingle()
  await xabar(chat, `<b>${html(o.ism)}</b> — woblar\nBalans: <b>${Number(data?.balans ?? 0)}</b> · jami olingan: ${Number(data?.jami_ball ?? 0)}`, orqaga)
}

type ProbniyKabinet = {
  holat: string
  sinov_sana: string | null
  yozilmoqchi: boolean
  guruh: { nom: string; boshlanish: string; tugash: string; fan: string | null; ustoz: string | null } | null
  darslar: string[]
  davomat: { sana: string; holat: string }[]
  woblar: number
}

/** Probniy kabineti botda (0102): guruh, ustoz, keyingi darslar, davomat, woblar. Narx yo'q. */
async function probniyKabinet(chat: number, p: Ulanish) {
  const { data, error } = await db().rpc('probniy_kabinet_lid', { p_lead: p.lead_id! })
  if (bazaXato('probniy_kabinet', error)) return xabar(chat, TEXNIK)
  const k = data as unknown as ProbniyKabinet | null
  if (!k || k.holat === 'yopiq' || k.holat === 'kutilmoqda') {
    return xabar(chat, 'Sinov davri tugagan. Qaytadan yozilish uchun markaz administratori bilan bog‘laning.', orqaga)
  }
  if (k.holat === 'oquvchi') return xabar(chat, 'Siz guruhga yozildingiz — menyuda o‘quvchi bo‘limi ochiladi. /menyu', orqaga)
  const kelgan = k.davomat.filter((d) => d.holat === 'keldi').length
  const qator = [
    `<b>${html(p.ism)}</b> — sinov darslari`,
    k.guruh ? `${html(k.guruh.fan ?? k.guruh.nom)} · ustoz: ${html(k.guruh.ustoz ?? '—')}` : '',
    k.guruh ? `Vaqti: ${vaqt(k.guruh.boshlanish)}–${vaqt(k.guruh.tugash)}` : '',
    k.sinov_sana ? `Sinov darsi: ${sana(k.sinov_sana)}` : '',
    '',
    k.darslar.length ? `Keyingi darslar: ${k.darslar.slice(0, 4).map((d) => sana(d)).join(', ')}` : '',
    `Qatnashgan: <b>${kelgan}</b> · woblar: <b>${k.woblar}</b>`,
    k.holat === 'yoqotildi' ? '\nSinov davri yakunlandi. Fikringiz o‘zgarsa — administratorga yozing.' : '',
  ].filter((x) => x !== '')
  const tugma: Tugma[][] = k.holat === 'sinov' && !k.yozilmoqchi ? [[{ text: 'Guruhga yozilmoqchiman', callback_data: 'y' }]] : []
  await xabar(chat, qator.join('\n'), [...tugma, ...orqaga])
}

async function probniyYozilmoqchi(chat: number, p: Ulanish) {
  const { data, error } = await db().rpc('probniy_yozilmoqchi_lid', { p_lead: p.lead_id! })
  if (error) return xabar(chat, 'Sinov davri faol emas — administrator bilan bog‘laning.', orqaga)
  const l = data as { ism: string; telefon: string; guruh: string | null } | null
  if (process.env.VERCEL_ENV === 'production') {
    await xabar(
      Number(HISOBOT_GURUH),
      [
        '<b>[BOT] PROBNIY — guruhga yozilmoqchi</b>',
        `${html(l?.ism ?? p.ism)} · ${html(l?.telefon ?? '')}`,
        l?.guruh ? `Guruh: ${html(l.guruh)}` : '',
        `Lidlar: ${saytManzil()}/crm/lidlar`,
      ].filter(Boolean).join('\n'),
    )
  }
  await xabar(chat, 'So‘rovingiz yuborildi! Administrator tez orada siz bilan bog‘lanadi.', orqaga)
}

async function ustozBugun(chat: number, ustozlar: string[]) {
  const { data } = await db().from('v_bugungi_darslar').select('group_id, nom, boshlanish, tugash, belgilangan, oquvchilar')
    .in('teacher_id', ustozlar).order('boshlanish')
  const sayt = saytManzil()
  const d = data ?? []
  if (!d.length) return xabar(chat, 'Bugun darsingiz yo‘q.', orqaga)
  const tugmalar: Tugma[][] = d.map((x) => [{ text: `${vaqt(x.boshlanish)} davomat`, url: `${sayt}/crm/davomat/${x.group_id}` }])
  const xona = await xonaNomlari(d.map((x) => x.group_id))
  const matn = d.map(
    (x) =>
      `${vaqt(x.boshlanish)}–${vaqt(x.tugash)} · ${html(x.nom)}${xona.get(x.group_id) ? ` · ${html(xona.get(x.group_id)!)} xonasi` : ''} · ${
        x.oquvchilar
      } o‘quvchi · ${x.belgilangan ? 'belgilangan' : '<b>belgilanmagan</b>'}`,
  )
  await xabar(chat, `<b>Bugungi darslar</b> · ${sana(bugunToshkent())}\n${matn.join('\n')}\n\nDavomat saytda belgilanadi:`, [...tugmalar, ...orqaga])
}

async function hisobot(chat: number) {
  // Guruhga 19:40 da ketadigan hisobotning o'zi (src/lib/kunlik-hisobot.ts)
  await xabar(chat, await kunlikHisobotMatn(), orqaga)
}

async function qarzdorlar(chat: number) {
  const { data } = await db().from('v_qarzdorlar').select('fish, qarz').order('qarz', { ascending: false }).limit(15)
  const royxat = (data ?? []).map((q, i) => `${i + 1}. ${html(q.fish)} — ${pul(q.qarz)}`)
  await xabar(chat, '<b>Qarzdorlar</b> (eng kattadan)\n' + (royxat.join('\n') || 'Qarzdor yo‘q.'), orqaga)
}
