import { farzandBiriktir, farzandUzish } from '@/app/crm/ota-onalar/actions'
import Link from 'next/link'
import { loginNomi } from '@/lib/login'
import { ketishNomi } from '@/lib/ketish'
import { royxatOl, royxatVariantlari, royxatNomi } from '@/lib/royxat'
import { KETISH_IZOH_NAQSH, KETISH_IZOH_TALABI } from '@/lib/reyting'
import { notFound } from 'next/navigation'
import { talabRol, staffmi, adminmi } from '@/lib/auth'
import { createClient } from '@/lib/supabase/server'
import { supabaseSozlanganmi } from '@/lib/supabase/env'
import { Card, CardHeader, Stat, Badge, Empty, Button } from '@/components/ui'
import { Maydon, Xabar, kirishKlass } from '@/components/forma'
import { Yuborish } from '@/components/yuborish'
import { guruhgaBiriktir, guruhAlmashtir, qoshilganSanaOzgartir, guruhdanChiqar, chegirmaOzgartir, tuzatishBekor, tuzatishTahrir, vipOzgartir, oquvchiArxivla, fanArxivla, fanQayta, oquvchiXatoOchir } from '../actions'
import { ChegirmaMaydonlari } from '../bolaklar'
import { TuzatishOynasi } from './tuzatish-oyna'
import { BoshqaTuzatish } from './boshqa-tuzatish'
import { MuzlatishBlok, type Muzlatish } from './muzlatish'
import { HisobForma } from '@/components/hisob'
import { Sarlavha, Ulanmagan } from '@/components/crm'
import { IconArrowLeft, IconPhone } from '@/components/icons'
import { pul, sana, telefon, jadval, davrNomi, joriyDavr, bugunToshkent } from '@/lib/format'
import type { StudentStatus, PaymentMethod, AttendanceStatus } from '@/lib/types'
import { SanaKiritish } from '@/components/sana-kiritish'

export const metadata = { title: 'O‘quvchi profili' }

/** YYYY-MM-DD dan keyingi kun */
function kunKeyin(s: string): string {
  const d = new Date(`${s}T00:00:00Z`)
  d.setUTCDate(d.getUTCDate() + 1)
  return d.toISOString().slice(0, 10)
}
export const dynamic = 'force-dynamic'

const HOLAT_NOMI: Record<StudentStatus, string> = {
  faol: 'Faol',
  tanaffus: 'Tanaffus',
  ketgan: 'Ketgan',
}

/** yozilish_oylari() holati → belgi rangi */
const HOLAT_TONI: Record<string, 'ok' | 'accent' | 'brand' | 'jim'> = {
  "To'liq": 'ok',
  Ortiqcha: 'ok',
  Oldindan: 'ok',
  Bepul: 'ok',
  Qisman: 'accent',
  "To'lanmagan": 'brand',
  "Hisob yo'q": 'jim',
}


const DAVOMAT_NOMI: Record<AttendanceStatus, string> = {
  keldi: 'Keldi',
  kelmadi: 'Kelmadi',
}

export default async function OquvchiProfil({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>
  searchParams: Promise<{ ok?: string; xato?: string; qayta?: string }>
}) {
  const [{ id }, xabar] = await Promise.all([params, searchParams])
  // Ustozda faqat botdagi huquq: davomat, guruhlari, woblar. O'quvchi
  // profili (telefonlar, to'lovlar) — xodim ishi.
  const profil = await talabRol('admin', 'direktor', 'qabulxona')
  if (!supabaseSozlanganmi()) return <Ulanmagan nom="O‘quvchi profili" />

  const supabase = await createClient()
  const ketishRoyxat = await royxatOl(supabase, 'ketish_sabab')
  const usulRoyxat = await royxatOl(supabase, 'tolov_usul')
  const pulKoradi = staffmi(profil.rol)
  const { data: tosiqlar } = pulKoradi
    ? await supabase.rpc('oquvchi_ochirish_tosiqlar', { p_student: id })
    : { data: null }
  const ochirishTosiqlari = (tosiqlar ?? []) as string[]

  const { data: oquvchi } = await supabase
    .from('students')
    .select('id, fish, tugilgan_sana, ota_tel, ona_tel, shaxsiy_tel, qoshilgan_sana, holat, izoh, profile_id, ota_ona_id, arxiv_sana, arxiv_sabab, ketish_sababi')
    .eq('id', id)
    .maybeSingle()

  if (!oquvchi) notFound()

  const davr = joriyDavr()

  const [
    { data: yozilishlar },
    { data: balans },
    { data: tolovlar },
    { data: davomat },
    { data: woblr },
    { data: barchaGuruhlar },
    { data: tuzatishlar },
    { data: oylar },
    { data: keyingiOylar },
    { data: muzlatishlarXom },
  ] = await Promise.all([
    supabase
      .from('enrollments')
      .select(
        'id, group_id, boshlandi, tugadi, holat, ketish_sababi, ketish_izoh, chegirma_summa, chegirma_oy, chegirma2_summa, chegirma2_oy, chegirma_sabab, vip, vip_dan, groups(nom, subject_id, boshlanish, tugash, kunlar, oylik_narx, teachers(ism))',
      )
      .eq('student_id', id)
      .order('boshlandi', { ascending: false }),
    supabase.from('v_enrollment_balance').select('enrollment_id, hisoblangan, tolangan, qarz').eq('student_id', id),
    pulKoradi
      ? supabase
          .from('payments')
          .select('id, sana, davr, summa, usul, tasdiqlangan, bekor, izoh, manba')
          .eq('student_id', id)
          .order('sana', { ascending: false })
          .limit(12)
      : Promise.resolve({ data: [] }),
    supabase.from('v_attendance_monthly').select('davr, group_id, darslar, kelgan, foiz').eq('student_id', id).order('davr', { ascending: false }).limit(6),
    supabase.from('v_woblr_balance').select('jami_ball, sarflangan, balans').eq('student_id', id).maybeSingle(),
    pulKoradi
      ? supabase.from('groups').select('id, nom, subject_id').eq('holat', 'faol').order('nom')
      : Promise.resolve({ data: [] as { id: string; nom: string; subject_id: string | null }[] }),
    // RLS: pulni ko'radiganlar; o'quvchining yozilishlari bo'yicha
    pulKoradi
      ? supabase
          .from('tuzatishlar')
          .select('id, enrollment_id, davr, summa, sabab, bekor, bekor_sabab, created_at, turi, qaytarish, maosh_holati, enrollments!inner(student_id)')
          .eq('enrollments.student_id', id)
          .order('davr', { ascending: false })
          .order('id', { ascending: false })
      : Promise.resolve({ data: [] }),
    // Oyma-oy to'lov holati (0030): Qisman / To'liq / Ortiqcha / Oldindan
    pulKoradi ? supabase.rpc('yozilish_oylari', { p_student: id }) : Promise.resolve({ data: [] }),
    pulKoradi ? supabase.rpc('keyingi_oylar', { p_student: id }) : Promise.resolve({ data: [] }),
    // Muzlatishlar (0149)
    supabase
      .from('muzlatishlar')
      .select('id, enrollment_id, dan, gacha, sabab, izoh, bekor, bekor_sabab, xato')
      .eq('student_id', id)
      .order('dan', { ascending: false }),
  ])

  /* Hisobi bormi — email profilda turadi (0012), RLS uni adminga ko'rsatadi */
  const { data: hisob } = pulKoradi && oquvchi.profile_id
    ? await supabase.from('profiles').select('email').eq('id', oquvchi.profile_id).maybeSingle()
    : { data: null }

  /* Ota-ona hisobi — students.ota_ona_id (0116). Biriktirish uchun — ota-ona hisoblari ro'yxati */
  const otaOnaAdmin = adminmi(profil.rol)
  const [{ data: otaOnaHisob }, { data: otaOnalarXom }] = await Promise.all([
    pulKoradi && oquvchi.ota_ona_id
      ? supabase.from('profiles').select('id, email, ism').eq('id', oquvchi.ota_ona_id).maybeSingle()
      : Promise.resolve({ data: null }),
    otaOnaAdmin && !oquvchi.ota_ona_id
      ? supabase.from('profiles').select('id, ism, email').eq('rol', 'ota_ona').eq('holat', 'faol').order('ism')
      : Promise.resolve({ data: [] }),
  ])
  const otaOnalar = (otaOnalarXom ?? []) as { id: string; ism: string; email: string | null }[]

  type Yozilish = {
    id: string
    group_id: string
    boshlandi: string
    tugadi: string | null
    holat: string
    ketish_sababi: string | null
    ketish_izoh: string | null
    chegirma_summa: number
    chegirma_oy: number | null
    chegirma2_summa: number
    chegirma2_oy: number | null
    chegirma_sabab: string | null
    vip: boolean
    vip_dan: string | null
    groups: {
      nom: string
      subject_id: string | null
      boshlanish: string
      tugash: string
      kunlar: number[]
      oylik_narx: number
      teachers: { ism: string } | null
    } | null
  }

  const yList = (yozilishlar ?? []) as unknown as Yozilish[]
  const muzlatishlar = (muzlatishlarXom ?? []) as Muzlatish[]
  const bMap = new Map(
    ((balans ?? []) as { enrollment_id: string; hisoblangan: number; tolangan: number; qarz: number }[]).map(
      (b) => [b.enrollment_id, b],
    ),
  )

  type TuzatishQatori = {
    id: number; enrollment_id: string; davr: string; summa: number; sabab: string; bekor: boolean; bekor_sabab: string | null
    created_at: string; turi: 'qolda' | 'darslar'; qaytarish: 'keyingi_oy' | 'naqd'; maosh_holati: string | null
  }
  const tuzList = (tuzatishlar ?? []) as unknown as TuzatishQatori[]
  const tuzatishAdmin = adminmi(profil.rol)

  type OyQatori = { enrollment_id: string; davr: string; kerak: number; tolangan: number; holat: string }
  const oyList = (oylar ?? []) as unknown as OyQatori[]

  /* Keyingi oy qancha to'laydi — faol yozilishlar uchun (0030, bitta so'rov) */
  const keyingi = new Map(
    ((keyingiOylar ?? []) as { enrollment_id: string; summa: number | null }[])
      .filter((k) => k.summa !== null)
      .map((k) => [k.enrollment_id, Number(k.summa)]),
  )
  const arxivda = oquvchi.holat === 'ketgan'
  // Bir guruhdagi yozilishlar bitta kartada (14.11): ketib qaytgan davrlar ichida alohida
  const toplamlar: Yozilish[][] = []
  {
    const joy = new Map<string, Yozilish[]>()
    for (const y of yList) {
      const t = joy.get(y.group_id)
      if (t) t.push(y)
      else {
        const yangi = [y]
        joy.set(y.group_id, yangi)
        toplamlar.push(yangi)
      }
    }
  }
  // Qayta o'qish (0124): har fanning eng oxirgi yopilgan yozilishi, shu fanda faol yozilish bo'lmasa
  const faolGuruhlar = (barchaGuruhlar ?? []) as { id: string; nom: string; subject_id: string | null }[]
  const qaytaMumkin = new Set<string>()
  {
    const korilgan = new Set<string>()
    const tartib = [...yList].sort((a, b) => (b.tugadi ?? b.boshlandi).localeCompare(a.tugadi ?? a.boshlandi))
    for (const y of tartib) {
      const fan = y.groups?.subject_id ?? `g:${y.group_id}`
      if (korilgan.has(fan)) continue
      korilgan.add(fan)
      if (y.holat === 'tugagan') qaytaMumkin.add(y.id)
    }
  }
  const ertasi = (d: string) => {
    const x = new Date(`${d}T00:00:00Z`)
    x.setUTCDate(x.getUTCDate() + 1)
    return x.toISOString().slice(0, 10)
  }

  const jamiQarz = [...bMap.values()].reduce((a, b) => a + (Number(b.qarz) || 0), 0)
  const jamiTolangan = [...bMap.values()].reduce((a, b) => a + (Number(b.tolangan) || 0), 0)

  type Tolov = {
    id: number
    sana: string
    davr: string
    summa: number
    usul: PaymentMethod | null
    tasdiqlangan: boolean
    bekor: boolean
    izoh: string | null
    manba: string
  }
  const tList = (tolovlar ?? []) as unknown as Tolov[]

  type Davomat = { davr: string; group_id: string; darslar: number; kelgan: number; foiz: number }
  const dList = (davomat ?? []) as unknown as Davomat[]

  const w = (woblr ?? null) as { jami_ball: number; sarflangan: number; balans: number } | null

  const telefonlar = [
    oquvchi.shaxsiy_tel ? { nom: 'Shaxsiy', raqam: oquvchi.shaxsiy_tel } : null,
    oquvchi.ota_tel ? { nom: 'Ota', raqam: oquvchi.ota_tel } : null,
    oquvchi.ona_tel ? { nom: 'Ona', raqam: oquvchi.ona_tel } : null,
  ].filter((x): x is { nom: string; raqam: string } => Boolean(x))

  return (
    <div className="flex flex-col gap-4 px-5 py-5 lg:px-7">
      <Link
        href="/crm/oquvchilar"
        className="flex items-center gap-2 text-[13px] text-ink-3 transition hover:text-ink"
      >
        <IconArrowLeft size={15} />
        O‘quvchilar
      </Link>

      <Sarlavha
        nom={oquvchi.fish}
        izoh={
          <>
            {oquvchi.id} · qo‘shilgan {sana(oquvchi.qoshilgan_sana)}
            {oquvchi.tugilgan_sana ? ` · tug‘ilgan ${sana(oquvchi.tugilgan_sana)}` : ''}
          </>
        }
        amal={
          <div className="flex flex-wrap items-center gap-2">
            <Badge ton={oquvchi.holat === 'faol' ? 'ok' : oquvchi.holat === 'tanaffus' ? 'accent' : 'jim'}>
              {HOLAT_NOMI[oquvchi.holat as StudentStatus]}
            </Badge>
            {pulKoradi && (
              <>
                <Button href={`/crm/oquvchilar/${oquvchi.id}/tahrir`} variant="ikkilamchi">
                  Tahrirlash
                </Button>
                <Button href={`/crm/tolovlar/yangi?oquvchi=${oquvchi.id}`}>To‘lov qo‘shish</Button>
              </>
            )}
          </div>
        }
      />

      <Xabar ok={xabar.ok} xato={xabar.xato} />

      {arxivda && (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-[11px] border border-line bg-surface-2 px-4 py-3">
          <span className="text-[13px]">
            <b>Arxivda</b>
            {oquvchi.arxiv_sana ? ` · ${sana(oquvchi.arxiv_sana)} dan` : ''}
            {oquvchi.ketish_sababi ? ` · ${ketishNomi(oquvchi.ketish_sababi, ketishRoyxat)}` : ''}
            {oquvchi.arxiv_sabab ? ` · ${oquvchi.arxiv_sabab}` : ''} — qarzi saqlanadi.
          </span>
          {pulKoradi && (
            <Button href={`/crm/oquvchilar/${oquvchi.id}/qaytarish`}>Arxivdan qaytarish</Button>
          )}
        </div>
      )}

      <div className="grid grid-cols-2 gap-3.5 xl:grid-cols-4">
        {pulKoradi && (
          <>
            <Stat label="Qarz" value={jamiQarz} sub="so‘m" ton={jamiQarz > 0 ? 'brand' : 'ok'} border={jamiQarz > 0 ? 'brand' : undefined} href={`/crm/oquvchilar/${oquvchi.id}?b=qarz`} />
            <Stat label="Jami to‘langan" value={jamiTolangan} sub="so‘m" href={`/crm/tolovlar?filtr=faol&q=${oquvchi.id}`} />
          </>
        )}
        <Stat
          href={`/crm/oquvchilar/${oquvchi.id}?b=guruh`}
          label="Guruhlari"
          value={yList.filter((y) => y.holat !== 'tugagan').length}
          sub={`jami ${yList.length} ta yozilish`}
        />
        <Stat
          href={`/crm/woblr/tarix?oquvchi=${oquvchi.id}&dan=2025-01-01`}
          label="Woblar"
          value={w ? Number(w.balans) : 0}
          sub={w ? `jami ${Number(w.jami_ball)} woblar olgan` : 'hali woblar berilmagan'}
          ton="accent"
        />
      </div>

      <div className="grid grid-cols-1 gap-3.5 lg:grid-cols-[minmax(0,1.3fr)_minmax(0,1fr)]">
        {/* ── Guruhlari ── */}
        <Card className="flex flex-col">
          <CardHeader title="Guruhlari" meta={`${toplamlar.length} ta`} />
          <div className="flex flex-col gap-2.5 px-5 pb-4">
            {yList.length === 0 ? (
              <Empty>Hech qaysi guruhga yozilmagan.</Empty>
            ) : (
              (() => {
              const blok = (y: Yozilish, ichki: boolean) => {
                const b = bMap.get(y.id)
                const qarz = Number(b?.qarz ?? 0)
                return (
                  <div
                    key={y.id}
                    data-belgi={ichki ? undefined : `${y.holat !== 'tugagan' ? 'guruh' : ''}${qarz > 0 ? ' qarz' : ''}`}
                    className={
                      ichki
                        ? 'flex flex-wrap items-start justify-between gap-3 border-t border-line-soft pt-3'
                        : 'flex flex-wrap items-start justify-between gap-3 rounded-[10px] border border-line px-4 py-3'
                    }
                  >
                    <div className="flex min-w-0 flex-col gap-1">
                      {ichki ? (
                        <span className="flex flex-wrap items-center gap-2 text-[12.5px] font-semibold">
                          <Badge ton={y.holat === 'tugagan' ? 'jim' : 'ok'}>{y.holat === 'tugagan' ? 'oldingi davr' : 'hozirgi davr'}</Badge>
                          {y.vip && <Badge ton="accent">VIP</Badge>}
                        </span>
                      ) : (
                        <>
                          <span className="flex flex-wrap items-center gap-2 text-[13.5px] font-semibold">
                            <Link href={`/crm/guruhlar/${y.group_id}`} className="hover:text-brand hover:underline">
                              {y.groups?.nom ?? '—'}
                            </Link>
                            {y.vip && <Badge ton="accent">VIP</Badge>}
                          </span>
                          <span className="text-[12px] text-ink-3">
                            {y.groups?.teachers?.ism ?? '[ANIQLANMAGAN]'} ·{' '}
                            {jadval(y.groups?.boshlanish ?? null, y.groups?.tugash ?? null, y.groups?.kunlar ?? null)}
                          </span>
                        </>
                      )}
                      <span className="text-[12px] text-ink-3">
                        {sana(y.boshlandi)} dan {y.tugadi ? `${sana(y.tugadi)} gacha` : 'hozirgacha'}
                        {y.holat === 'tugagan' && (
                          <>
                            {' · ketdi: '}
                            {ketishNomi(y.ketish_sababi, ketishRoyxat)}
                            {y.ketish_izoh ? ` (${y.ketish_izoh})` : ''}
                          </>
                        )}
                        {y.chegirma_summa > 0 && (
                          <>
                            {' · chegirma '}
                            {pul(y.chegirma_summa)}
                            {y.chegirma_oy === null ? ' (doimiy)' : ` (${y.chegirma_oy} oy)`}
                            {y.chegirma2_summa > 0 &&
                              ` → ${pul(y.chegirma2_summa)}${y.chegirma2_oy === null ? ' (doimiy)' : ` (${y.chegirma2_oy} oy)`}`}
                          </>
                        )}
                      </span>
                    </div>

                    {pulKoradi && (
                      <div className="flex flex-col items-end gap-0.5">
                        {!ichki && <span className="lbl">oyiga {pul(y.groups?.oylik_narx ?? 0)}</span>}
                        <span
                          className={`tnum font-[family-name:var(--font-mono)] text-[13px] ${
                            qarz > 0 ? 'text-brand' : 'text-ok'
                          }`}
                        >
                          {qarz > 0 ? `qarz ${pul(qarz)}` : 'qarzi yo‘q'}
                        </span>
                      </div>
                    )}

                    {pulKoradi && y.holat !== 'tugagan' && (
                      <details className="w-full">
                        <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Chegirmani o‘zgartirish</summary>
                        <form action={chegirmaOzgartir} className="mt-2 flex flex-col gap-2">
                          <input type="hidden" name="student_id" value={oquvchi.id} />
                          <input type="hidden" name="enrollment_id" value={y.id} />
                          <ChegirmaMaydonlari qiymat={y} ochiq sarlavha="Bosqichlar" />
                          <p className="text-[11.5px] text-ink-3">
                            Saqlanganda hamma oylar yangi chegirma bilan qayta hisoblanadi (Sheets’dagi kabi).
                          </p>
                          <Yuborish kutish="…">Chegirmani saqlash</Yuborish>
                        </form>
                      </details>
                    )}

                    {(pulKoradi || muzlatishlar.some((m) => m.enrollment_id === y.id)) && (
                      <MuzlatishBlok
                        studentId={oquvchi.id}
                        enrollmentId={y.id}
                        boshlandi={y.boshlandi}
                        royxat={muzlatishlar.filter((m) => m.enrollment_id === y.id)}
                        boshqaradi={otaOnaAdmin}
                        faol={y.holat !== 'tugagan'}
                      />
                    )}

                    {pulKoradi && (oyList.some((o) => o.enrollment_id === y.id) || keyingi.has(y.id)) && (
                      <div className="flex w-full flex-col gap-1 rounded-[9px] border border-line-soft px-3 py-2.5">
                        <span className="lbl">To‘lov holati (oyma-oy)</span>
                        {oyList
                          .filter((o) => o.enrollment_id === y.id)
                          .slice(0, 4)
                          .map((o) => (
                            <div key={o.davr} className="flex flex-wrap items-center justify-between gap-2 text-[12.5px]">
                              <span>{davrNomi(o.davr)}</span>
                              <span className="flex items-center gap-2">
                                <span className="tnum font-[family-name:var(--font-mono)] text-[12px] text-ink-3">
                                  {pul(o.tolangan)} / {pul(o.kerak)}
                                </span>
                                <Badge ton={HOLAT_TONI[o.holat] ?? 'jim'}>{o.holat.replace("'", '‘')}</Badge>
                              </span>
                            </div>
                          ))}
                        {keyingi.has(y.id) && (
                          <div className="flex items-center justify-between gap-2 border-t border-line-soft pt-1.5 text-[12.5px]">
                            <span>Keyingi oy to‘laydi</span>
                            <span className="tnum font-[family-name:var(--font-mono)] font-semibold">{pul(keyingi.get(y.id))} so‘m</span>
                          </div>
                        )}
                      </div>
                    )}

                    {tuzatishAdmin && y.holat !== 'tugagan' && (
                      <details className="w-full">
                        <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">
                          {y.vip ? `VIP${y.vip_dan ? ` (${y.vip_dan} dan)` : ''} — o‘zgartirish` : 'VIP qilish (to‘lamaydi)'}
                        </summary>
                        <form action={vipOzgartir} className="mt-2 flex flex-wrap items-end gap-2">
                          <input type="hidden" name="student_id" value={oquvchi.id} />
                          <input type="hidden" name="enrollment_id" value={y.id} />
                          <input type="hidden" name="vip" value={y.vip ? '0' : '1'} />
                          {!y.vip && (
                            <Maydon nom="Qaysi oydan" izoh="Bo‘sh — boshidan">
                              <input type="month" name="dan" defaultValue={davr} className={kirishKlass} />
                            </Maydon>
                          )}
                          <Yuborish kutish="…">{y.vip ? 'VIP ni olib tashlash' : 'VIP qilish'}</Yuborish>
                        </form>
                      </details>
                    )}

                    {pulKoradi && tuzList.some((t) => t.enrollment_id === y.id) && (
                      <div className="flex w-full flex-col gap-1.5 rounded-[9px] bg-surface-2 px-3 py-2.5">
                        <span className="lbl">Qayta hisoblar (oydan ayirilgan)</span>
                        {tuzList
                          .filter((t) => t.enrollment_id === y.id)
                          .map((t) => (
                            <div key={t.id} className="flex flex-wrap items-center justify-between gap-2 text-[12.5px]">
                              <span className={t.bekor ? 'text-ink-4 line-through' : ''}>
                                {davrNomi(t.davr)} · −{pul(t.summa)} · {t.sabab}
                                {t.turi === 'qolda' && <Badge ton="jim">{t.created_at < '2026-11-28' ? 'qo‘lda (eski)' : 'qo‘lda'}</Badge>}
                                {t.qaytarish === 'naqd' && <Badge ton="accent">naqd qaytarildi</Badge>}
                                {t.maosh_holati === 'kutilmoqda' && <Badge ton="brand">ustoz qismi: qaror kutilmoqda</Badge>}
                              </span>
                              {t.bekor ? (
                                <span className="text-[11px] text-ink-4">bekor{t.bekor_sabab ? `: ${t.bekor_sabab}` : ''}</span>
                              ) : (
                                tuzatishAdmin && (
                                  <span className="flex flex-wrap items-center gap-1">
                                    {t.turi === 'qolda' && (
                                    <details className="group">
                                      <summary className="flex min-h-11 cursor-pointer list-none items-center rounded-[9px] border border-line px-3 text-[12px] text-ink-2 transition hover:border-ink-3 hover:text-ink">Tahrirlash</summary>
                                      <form action={tuzatishTahrir} className="mt-1 flex flex-wrap items-end gap-2">
                                        <input type="hidden" name="student_id" value={oquvchi.id} />
                                        <input type="hidden" name="id" value={t.id} />
                                        <Maydon nom="Ayiriladi">
                                          <input name="summa" required inputMode="decimal" defaultValue={t.summa} className={`${kirishKlass} w-32`} />
                                        </Maydon>
                                        <Maydon nom="Sabab">
                                          <input name="sabab" required defaultValue={t.sabab} className={kirishKlass} />
                                        </Maydon>
                                        <Yuborish kutish="…">Saqlash</Yuborish>
                                      </form>
                                    </details>
                                    )}
                                    <form action={tuzatishBekor}>
                                      <input type="hidden" name="student_id" value={oquvchi.id} />
                                      <input type="hidden" name="id" value={t.id} />
                                      <button type="submit" className="min-h-11 rounded-[9px] border border-line px-3 text-[12px] text-ink-2 transition hover:border-brand-line hover:text-brand">
                                        Bekor qilish
                                      </button>
                                    </form>
                                  </span>
                                )
                              )}
                            </div>
                          ))}
                      </div>
                    )}

                    {tuzatishAdmin && (
                      <details className="w-full">
                        {/* Pastdagi bo'limlar kabi oddiy summary — brauzerning ▶/▼ belgisi; belgi o'lchami va rangi ular bilan bir xil */}
                        <summary className="cursor-pointer py-3 text-[12.5px] font-semibold text-ink-2 hover:text-ink marker:text-[12px] marker:font-normal marker:text-ink-3">
                          Qayta hisoblash — kelmagan darslar
                        </summary>
                        <TuzatishOynasi
                          studentId={oquvchi.id}
                          enrollmentId={y.id}
                          boshlandi={y.boshlandi}
                          tugadi={y.tugadi}
                          standartDavr={y.tugadi && y.tugadi.slice(0, 7) < davr ? y.tugadi.slice(0, 7) : davr}
                        />
                        <details className="mt-3 border-t border-line-soft pt-2">
                          <summary className="cursor-pointer py-3 text-[12px] text-ink-3 hover:text-ink">
                            Boshqa qayta hisob (qo‘lda summa)
                          </summary>
                          <BoshqaTuzatish
                            studentId={oquvchi.id}
                            enrollmentId={y.id}
                            boshlandi={y.boshlandi}
                            tugadi={y.tugadi}
                            standartDavr={y.tugadi && y.tugadi.slice(0, 7) < davr ? y.tugadi.slice(0, 7) : davr}
                            darslarTuzatish={tuzList
                              .filter((t) => t.enrollment_id === y.id && t.turi === 'darslar' && !t.bekor)
                              .map((t) => ({ davr: t.davr, summa: t.summa, sabab: t.sabab }))}
                          />
                        </details>
                      </details>
                    )}

                    {pulKoradi && (
                      <details className="w-full">
                        <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Qo‘shilgan sanani o‘zgartirish</summary>
                        <form action={qoshilganSanaOzgartir} className="mt-2 flex flex-col gap-2">
                          <input type="hidden" name="student_id" value={oquvchi.id} />
                          <input type="hidden" name="enrollment_id" value={y.id} />
                          <div className="flex flex-wrap items-end gap-2">
                            <Maydon nom="Guruhga qo‘shilgan sana">
                              <SanaKiritish name="sana" required defaultValue={y.boshlandi} max={y.tugadi ?? bugunToshkent()} className={kirishKlass} />
                            </Maydon>
                            <Yuborish kutish="…">Saqlash</Yuborish>
                          </div>
                          <p className="text-[12px] leading-snug text-ink-3">
                            Oylik hisob shu sanadan qayta yoziladi: oldingi oylar hisobdan olinadi, yetishmagan oylar qo‘shiladi, chegirma oylari yangidan sanaladi. Olib tashlanadigan oyga to‘lov bo‘lsa, saqlanmaydi.
                          </p>
                        </form>
                      </details>
                    )}
                    {pulKoradi && y.holat !== 'tugagan' && (
                      <details className="w-full">
                        <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Guruhni almashtirish</summary>
                        <form action={guruhAlmashtir} className="mt-2 flex flex-col gap-2">
                          <p className="text-[12.5px] leading-snug text-ink-2">
                            Shu fan ichida almashadi. Hozirgi guruh: <b className="text-ink">{y.groups?.nom ?? y.group_id}</b>
                          </p>
                          <input type="hidden" name="student_id" value={oquvchi.id} />
                          <input type="hidden" name="enrollment_id" value={y.id} />
                          <div className="grid grid-cols-1 gap-2 sm:grid-cols-[2fr_1fr]">
                            <Maydon nom="Yangi guruh">
                              <select name="group_id" required defaultValue="" className={kirishKlass}>
                                <option value="" disabled>Tanlang…</option>
                                {/* Faqat shu fanning boshqa guruhlari — ikkinchi fanga yozish "Guruhga biriktirish" orqali */}
                                {((barchaGuruhlar ?? []) as { id: string; nom: string; subject_id: string | null }[])
                                  .filter((g) => !y.groups?.subject_id || g.subject_id === y.groups.subject_id)
                                  .filter((g) => !yList.some((z) => z.group_id === g.id && z.holat !== 'tugagan'))
                                  .map((g) => (
                                    <option key={g.id} value={g.id}>{g.nom}</option>
                                  ))}
                              </select>
                            </Maydon>
                            <Maydon nom="Qaysi kundan">
                              <SanaKiritish name="sana" required defaultValue={bugunToshkent()} min={kunKeyin(y.boshlandi)} max={bugunToshkent()} className={kirishKlass} />
                            </Maydon>
                          </div>
                          <p className="text-[12px] leading-snug text-ink-3">
                            Shu kungacha davomat va hisob eski guruhda qoladi. Shu oyning hisobi, to‘lovi va shu kundan keyingi davomat yangi guruhga o‘tadi. Chegirma qolgan muddati bilan o‘tadi.
                          </p>
                          <Yuborish kutish="…">Almashtirish</Yuborish>
                        </form>
                      </details>
                    )}
                    {pulKoradi && y.holat !== 'tugagan' && (
                      <details className="w-full">
                        <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Fanni arxivga</summary>
                        <form action={fanArxivla} className="mt-2 flex flex-wrap items-end gap-2">
                          <input type="hidden" name="student_id" value={oquvchi.id} />
                          <input type="hidden" name="enrollment_id" value={y.id} />
                          <Maydon nom="Oxirgi kuni">
                            <SanaKiritish name="sana" required defaultValue={bugunToshkent()} min={y.boshlandi} className={kirishKlass} />
                          </Maydon>
                          <Maydon nom="Ketish sababi">
                            <select name="turi" required defaultValue="" className={kirishKlass}>
                              <option value="" disabled>
                                Tanlang…
                              </option>
                              {royxatVariantlari(ketishRoyxat).map((b) => (
                                <option key={b.kalit} value={b.kalit}>
                                  {b.nom}
                                </option>
                              ))}
                            </select>
                          </Maydon>
                          <Maydon nom="Izoh" izoh={KETISH_IZOH_TALABI}>
                            <input name="izoh" required minLength={15} pattern={KETISH_IZOH_NAQSH} title={KETISH_IZOH_TALABI} placeholder="Masalan: vaqti to‘g‘ri kelmadi, kechki guruh kerak" className={kirishKlass} />
                          </Maydon>
                          <Yuborish tur="xavfli" kutish="…">Arxivga</Yuborish>
                          <p className="w-full text-[11.5px] text-ink-3">
                            Faqat shu fan yopiladi, qolgan fanlari faol qoladi. Keyingi oylar hisoblanmaydi, qarzi saqlanadi.
                            {yList.filter((z) => z.holat !== 'tugagan').length === 1 && ' Bu oxirgi faol fani — o‘quvchi ham arxivga o‘tadi.'}
                          </p>
                        </form>
                      </details>
                    )}
                    {pulKoradi && y.holat !== 'tugagan' && (
                      <details className="w-full">
                        <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Guruhdan chiqarish (sababsiz)</summary>
                        <form action={guruhdanChiqar} className="mt-2 flex flex-wrap items-end gap-2">
                          <input type="hidden" name="student_id" value={oquvchi.id} />
                          <input type="hidden" name="enrollment_id" value={y.id} />
                          <Maydon nom="Oxirgi kuni" izoh="Keyingi oylar hisobdan olinadi">
                            <SanaKiritish name="sana" required defaultValue={bugunToshkent()} min={y.boshlandi} className={kirishKlass} />
                          </Maydon>
                          <Yuborish tur="xavfli" kutish="…">Chiqarish</Yuborish>
                        </form>
                      </details>
                    )}
                    {pulKoradi && qaytaMumkin.has(y.id) && y.tugadi && (() => {
                      const fanGuruhlari = faolGuruhlar.filter((g) => g.subject_id === (y.groups?.subject_id ?? null))
                      const boshla = ertasi(y.tugadi) > bugunToshkent() ? ertasi(y.tugadi) : bugunToshkent()
                      const oy = davrNomi(y.tugadi.slice(0, 7))
                      return (
                        <details className="w-full scroll-mt-24" id={`qayta-${y.id}`} open={xabar.qayta === y.id}>
                          <summary className="cursor-pointer text-[12px] font-semibold text-accent hover:text-ink">Qayta o‘qish</summary>
                          {fanGuruhlari.length === 0 ? (
                            <p className="mt-2 text-[12px] text-ink-3">Bu fanning ochiq guruhi yo‘q — avval guruh oching.</p>
                          ) : (
                            <form action={fanQayta} className="mt-2 flex flex-col gap-3">
                              <input type="hidden" name="student_id" value={oquvchi.id} />
                              <input type="hidden" name="enrollment_id" value={y.id} />
                              <input type="hidden" name="chegirma2_summa" value={y.chegirma2_summa || ''} />
                              <input type="hidden" name="chegirma2_oy" value={y.chegirma2_summa ? (y.chegirma2_oy ?? '') : ''} />
                              <input type="hidden" name="chegirma_sabab" value={y.chegirma_sabab ?? ''} />
                              <div className="flex flex-wrap items-end gap-2">
                                <Maydon nom="Guruh">
                                  <select name="group_id" required defaultValue={fanGuruhlari.some((g) => g.id === y.group_id) ? y.group_id : ''} className={kirishKlass}>
                                    <option value="" disabled>Tanlang…</option>
                                    {fanGuruhlari.map((g) => (
                                      <option key={g.id} value={g.id}>{g.nom}</option>
                                    ))}
                                  </select>
                                </Maydon>
                                <Maydon nom="Qaysi kundan" izoh={`${sana(y.tugadi)} dan keyin`}>
                                  <SanaKiritish name="sana" required min={ertasi(y.tugadi)} defaultValue={boshla} className={kirishKlass} />
                                </Maydon>
                                <Maydon nom="Chegirma (oyiga)" izoh="Bo‘sh — chegirmasiz">
                                  <input name="chegirma_summa" inputMode="numeric" defaultValue={y.chegirma_summa || ''} className={kirishKlass} />
                                </Maydon>
                                <Maydon nom="Necha oy" izoh="Bo‘sh — muddatsiz">
                                  <input name="chegirma_oy" inputMode="numeric" defaultValue={y.chegirma_summa && y.chegirma_oy ? y.chegirma_oy : ''} className={kirishKlass} />
                                </Maydon>
                              </div>
                              <div className="flex flex-col gap-2 rounded-[9px] bg-surface-2 px-3 py-2.5">
                                <span className="text-[12.5px] text-ink-2">
                                  <b>{oy}</b> ichida qaytsa (shu oyda ketgan): eski yozuvdagi shu oy hisobi qoladi. Yangisida shu oy uchun qancha to‘laydi — o‘zingiz yozing.
                                </span>
                                <div className="flex flex-wrap items-end gap-2">
                                  <Maydon nom="Shu oy uchun summa" izoh={`Faqat ${oy} da qaytsa majburiy`}>
                                    <input name="shu_oy" inputMode="numeric" placeholder="Masalan: 300 000" className={kirishKlass} />
                                  </Maydon>
                                  <Maydon nom="Izoh" izoh="Masalan: qolgan 4 dars">
                                    <input name="izoh" className={kirishKlass} />
                                  </Maydon>
                                </div>
                              </div>
                              <div>
                                <Yuborish tur="ok" kutish="…">Qayta ochish</Yuborish>
                              </div>
                            </form>
                          )}
                        </details>
                      )
                    })()}
                  </div>
                )
              }
              return toplamlar.map((t) => {
                if (t.length === 1) return blok(t[0], false)
                const g = t[0].groups
                const jamiQarz = t.reduce((a, y) => a + Number(bMap.get(y.id)?.qarz ?? 0), 0)
                const faol = t.some((y) => y.holat !== 'tugagan')
                const davrlar = [...t].sort((a, b) => a.boshlandi.localeCompare(b.boshlandi))
                return (
                  <div
                    key={`g-${t[0].group_id}`}
                    data-belgi={`${faol ? 'guruh' : ''}${jamiQarz > 0 ? ' qarz' : ''}`}
                    className="flex flex-col gap-3 rounded-[10px] border border-line px-4 py-3"
                  >
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div className="flex min-w-0 flex-col gap-1">
                        <span className="flex flex-wrap items-center gap-2 text-[13.5px] font-semibold">
                          <Link href={`/crm/guruhlar/${t[0].group_id}`} className="hover:text-brand hover:underline">
                            {g?.nom ?? '—'}
                          </Link>
                          <Badge ton="jim">{t.length} davr</Badge>
                        </span>
                        <span className="text-[12px] text-ink-3">
                          {g?.teachers?.ism ?? '[ANIQLANMAGAN]'} · {jadval(g?.boshlanish ?? null, g?.tugash ?? null, g?.kunlar ?? null)}
                        </span>
                        <span className="text-[12px] text-ink-2">
                          {davrlar.map((y, i) => (
                            <span key={y.id}>
                              {i > 0 && ' · '}
                              {sana(y.boshlandi)} – {y.tugadi ? sana(y.tugadi) : 'hozirgacha'}
                            </span>
                          ))}
                        </span>
                      </div>
                      {pulKoradi && (
                        <div className="flex flex-col items-end gap-0.5">
                          <span className="lbl">oyiga {pul(g?.oylik_narx ?? 0)}</span>
                          <span className={`tnum font-[family-name:var(--font-mono)] text-[13px] ${jamiQarz > 0 ? 'text-brand' : 'text-ok'}`}>
                            {jamiQarz > 0 ? `jami qarz ${pul(jamiQarz)}` : 'qarzi yo‘q'}
                          </span>
                        </div>
                      )}
                    </div>
                    {t.map((y) => blok(y, true))}
                  </div>
                )
              })
              })()
            )}

            {pulKoradi && (
              <details className="rounded-[10px] border border-dashed border-line px-4 py-3">
                <summary className="cursor-pointer text-[13px] font-semibold text-ink-2">+ Guruhga biriktirish</summary>
                <form action={guruhgaBiriktir} className="mt-3 flex flex-col gap-3">
                  <input type="hidden" name="student_id" value={oquvchi.id} />
                  <div className="grid grid-cols-1 gap-3 sm:grid-cols-[2fr_1fr]">
                    <Maydon nom="Guruh">
                      <select name="group_id" required defaultValue="" className={kirishKlass}>
                        <option value="" disabled>Tanlang…</option>
                        {((barchaGuruhlar ?? []) as { id: string; nom: string }[])
                          .filter((g) => !yList.some((y) => y.group_id === g.id && y.holat !== 'tugagan'))
                          .map((g) => (
                            <option key={g.id} value={g.id}>{g.nom}</option>
                          ))}
                      </select>
                    </Maydon>
                    <Maydon nom="Boshlagan sana">
                      <SanaKiritish name="boshlandi" defaultValue={bugunToshkent()} className={kirishKlass} />
                    </Maydon>
                  </div>
                  <ChegirmaMaydonlari />
                  <Yuborish>Biriktirish</Yuborish>
                </form>
              </details>
            )}

            {pulKoradi && !arxivda && (
              <details className="rounded-[10px] border border-dashed border-line px-4 py-3">
                <summary className="cursor-pointer text-[13px] text-ink-3 hover:text-ink">Arxivga o‘tkazish</summary>
                <form action={oquvchiArxivla} className="mt-3 flex flex-wrap items-end gap-2">
                  <input type="hidden" name="student_id" value={oquvchi.id} />
                  <Maydon nom="Oxirgi kuni">
                    <SanaKiritish name="sana" required defaultValue={bugunToshkent()} className={kirishKlass} />
                  </Maydon>
                  <Maydon nom="Ketish sababi">
                    <select name="turi" required defaultValue="" className={kirishKlass}>
                      <option value="" disabled>
                        Tanlang…
                      </option>
                      {royxatVariantlari(ketishRoyxat).map((b) => (
                        <option key={b.kalit} value={b.kalit}>
                          {b.nom}
                        </option>
                      ))}
                    </select>
                  </Maydon>
                  <Maydon nom="Izoh" izoh={KETISH_IZOH_TALABI}>
                    <input name="sabab" required minLength={15} pattern={KETISH_IZOH_NAQSH} title={KETISH_IZOH_TALABI} placeholder="Masalan: oilasi Chilonzorga ko‘chib ketdi" className={kirishKlass} />
                  </Maydon>
                  <Yuborish tur="xavfli" kutish="…">Arxivga</Yuborish>
                  <p className="w-full text-[11.5px] text-ink-3">
                    Hamma guruhdan shu kuni chiqariladi, keyingi oylar hisoblanmaydi. Qarzi saqlanadi; shu ID bilan qaytarish mumkin.
                  </p>
                </form>
              </details>
            )}

            {pulKoradi && (
              <details className="rounded-[10px] border border-dashed border-line px-4 py-3">
                <summary className="cursor-pointer text-[13px] text-ink-3 hover:text-ink">Xato kiritilgan — o‘chirish</summary>
                {ochirishTosiqlari.length > 0 ? (
                  <p className="mt-3 text-[12.5px] text-ink-2">
                    O‘chirib bo‘lmaydi, o‘quvchida bor: {ochirishTosiqlari.join(', ')}. Ikki marta kiritilgan bo‘lsa, birlashtirish kerak; ketgan bo‘lsa, arxivga o‘tkazing.
                  </p>
                ) : (
                  <form action={oquvchiXatoOchir} className="mt-3 flex flex-wrap items-end gap-2">
                    <input type="hidden" name="student_id" value={oquvchi.id} />
                    <Maydon nom="Sabab">
                      <input name="sabab" required placeholder="Masalan: ikki marta kiritilgan" className={kirishKlass} />
                    </Maydon>
                    <Maydon nom={`Tasdiq: ${oquvchi.id} deb yozing`}>
                      <input name="tasdiq" required autoComplete="off" className={kirishKlass} />
                    </Maydon>
                    <Yuborish tur="xavfli" kutish="…">O‘chirish</Yuborish>
                    <p className="w-full text-[11.5px] text-ink-3">
                      O‘quvchi guruh yozilishlari va hisoblari bilan o‘chadi, ID qayta berilmaydi. Nusxasi jurnalda qoladi.
                    </p>
                  </form>
                )}
              </details>
            )}
          </div>
        </Card>

        {/* ── O'ng ustun: Aloqa → Davomat → To'lov tarixi. Kompyuterda sticky (Guruhlar aylantirilganda joyida turadi),
             ekrandan baland bo'lsa o'zi aylanadi; tor ekranda oddiy oqim (sticky yo'q). top = yuqori panel (~61px) + bo'shliq ── */}
        <div className="flex flex-col gap-3.5 lg:sticky lg:top-[76px] lg:max-h-[calc(100dvh-88px)] lg:self-start lg:overflow-y-auto lg:overscroll-contain">
        {/* ── Aloqa ── */}
        <Card className="flex flex-col">
          <CardHeader title="Aloqa" />
          <div className="flex flex-col gap-2 px-5 pb-4">
            {telefonlar.length === 0 ? (
              <Empty>Telefon raqami yozilmagan.</Empty>
            ) : (
              telefonlar.map((t) => (
                <a
                  key={t.nom}
                  href={`tel:${t.raqam}`}
                  className="flex min-h-11 items-center gap-3 rounded-[10px] border border-line px-4 transition hover:border-ink-3"
                >
                  <IconPhone size={15} />
                  <span className="flex-1 font-[family-name:var(--font-mono)] text-[13px]">
                    {telefon(t.raqam)}
                  </span>
                  <span className="lbl">{t.nom}</span>
                </a>
              ))
            )}
            {oquvchi.izoh && (
              <p className="rounded-[10px] border border-dashed border-line px-4 py-3 text-[12.5px] leading-relaxed text-ink-2">
                {oquvchi.izoh}
              </p>
            )}

            {pulKoradi && (
              <HisobForma
                turi="oquvchi"
                nishon={oquvchi.id}
                ism={oquvchi.fish}
                bormi={Boolean(oquvchi.profile_id)}
                email={hisob?.email ?? null}
              />
            )}

            {/* 0116 — mavjud ota-onaga biriktirish / uzish (bir ota-onada bir nechta farzand) */}
            {otaOnaAdmin && otaOnaHisob && (
              <div className="flex flex-wrap items-center justify-between gap-2 rounded-[10px] border border-line px-4 py-2.5 text-[13px]">
                <span>
                  Ota-ona:{' '}
                  <Link href={`/crm/ota-onalar/${otaOnaHisob.id}`} className="font-semibold text-accent hover:text-brand">
                    {otaOnaHisob.ism}
                  </Link>
                </span>
                <form action={farzandUzish}>
                  <input type="hidden" name="student" value={oquvchi.id} />
                  <input type="hidden" name="qaytish" value={`/crm/oquvchilar/${oquvchi.id}`} />
                  <Yuborish tur="ikkilamchi" kutish="…">Uzish</Yuborish>
                </form>
              </div>
            )}
            {/* Ota-ona hisobi faqat "Ota-onalar" bo'limida yaratiladi (Jamshid, 03.11) — bu yerda faqat biriktirish */}
            {otaOnaAdmin && !otaOnaHisob && otaOnalar.length === 0 && (
              <div className="flex flex-wrap items-center justify-between gap-2 rounded-[10px] border border-dashed border-line px-4 py-2.5 text-[13px] text-ink-3">
                Ota-ona hisobi hali yo‘q.
                <Link href={`/crm/ota-onalar/yangi?farzand=${oquvchi.id}`} className="font-semibold text-accent hover:text-brand">
                  Ota-ona yaratish →
                </Link>
              </div>
            )}
            {/* dizayn-1: yig'iladigan — Aloqa qisqa bo'lsin, Davomat yuqoriroqda ko'rinsin */}
            {otaOnaAdmin && !otaOnaHisob && otaOnalar.length > 0 && (
              <details className="rounded-[10px] border border-dashed border-line px-4 py-1">
              <summary className="cursor-pointer py-2.5 text-[12px] text-ink-3 hover:text-ink">Ota-onaga biriktirish (hali bog‘lanmagan)</summary>
              <form action={farzandBiriktir} className="flex flex-col gap-2 pb-3 sm:flex-row sm:items-end">
                <input type="hidden" name="student" value={oquvchi.id} />
                <input type="hidden" name="qaytish" value={`/crm/oquvchilar/${oquvchi.id}`} />
                <Maydon nom="Mavjud ota-onaga biriktirish" izoh="Aka-uka / opa-singil: bir ota-ona hisobiga bir nechta farzand" className="flex-1">
                  <select name="ota_ona" required defaultValue="" className={kirishKlass}>
                    <option value="" disabled>Ota-onani tanlang</option>
                    {otaOnalar.map((o) => (
                      <option key={o.id} value={o.id}>
                        {o.ism} · {loginNomi(o.email)}
                      </option>
                    ))}
                  </select>
                </Maydon>
                <Yuborish tur="ikkilamchi">Biriktirish</Yuborish>
                <Link href={`/crm/ota-onalar/yangi?farzand=${oquvchi.id}`} className="inline-flex min-h-11 items-center text-[12.5px] font-semibold text-accent hover:text-brand">
                  yoki yangi ota-ona
                </Link>
              </form>
              </details>
            )}
          </div>
        </Card>

        {/* ── Davomat ── */}
        <Card className="flex flex-col">
          <CardHeader title="Davomat" meta={davrNomi(davr)} />
          <div className="flex flex-col gap-2 px-5 pb-4">
            {dList.length === 0 ? (
              <Empty>Hali davomat belgilanmagan.</Empty>
            ) : (
              dList.map((d) => (
                <Link
                  key={`${d.davr}-${d.group_id}`}
                  href={`/crm/davomat/${d.group_id}?oy=${d.davr}&b=oq:${oquvchi.id}`}
                  className="-mx-2 flex items-center justify-between gap-3 rounded-lg border-b border-line-soft px-2 py-2 transition last:border-0 hover:bg-surface-2"
                >
                  <span className="text-[12.5px]">{davrNomi(d.davr)}</span>
                  <span className="flex items-center gap-2.5">
                    <span className="text-[11.5px] text-ink-3">
                      {d.kelgan} / {d.darslar} dars
                    </span>
                    <Badge ton={d.foiz >= 80 ? 'ok' : d.foiz >= 60 ? 'accent' : 'brand'}>
                      {d.foiz}%
                    </Badge>
                  </span>
                </Link>
              ))
            )}
            <p className="lbl pt-1">
              Foiz = {DAVOMAT_NOMI.keldi} / belgilangan darslar
            </p>
          </div>
        </Card>

        {/* ── To'lov tarixi ── */}
        {pulKoradi && (
          <Card className="flex flex-col">
            <CardHeader title="To‘lov tarixi" meta="oxirgi 12 ta" />
            <div className="flex flex-col px-5 pb-4">
              {tList.length === 0 ? (
                <Empty>Hali to‘lov yo‘q.</Empty>
              ) : (
                tList.map((t) => (
                  <Link
                    key={t.id}
                    href={`/crm/tolovlar?id=${t.id}&b=tol:${t.id}`}
                    className="-mx-2 grid grid-cols-[auto_minmax(0,1fr)_auto] items-center gap-3 rounded-lg border-b border-line-soft px-2 py-2.5 transition last:border-0 hover:bg-surface-2"
                  >
                    <span className="tnum font-[family-name:var(--font-mono)] text-[11.5px] text-ink-3">
                      {sana(t.sana)}
                    </span>
                    <span className="flex min-w-0 flex-col gap-0.5">
                      <span className="truncate text-[12.5px]">
                        {davrNomi(t.davr)} uchun
                        {t.usul ? ` · ${royxatNomi(usulRoyxat, t.usul)}` : ' · usul [ANIQLANMAGAN]'}
                      </span>
                      {(t.bekor || !t.tasdiqlangan) && (
                        <span className="text-[11px] text-ink-3">
                          {t.bekor ? 'bekor qilingan' : 'direktor tasdig‘i kutilmoqda'}
                        </span>
                      )}
                    </span>
                    <span
                      className={`tnum font-[family-name:var(--font-mono)] text-[13px] ${
                        t.bekor ? 'text-ink-4 line-through' : t.tasdiqlangan ? 'text-ok' : 'text-accent'
                      }`}
                    >
                      {pul(t.summa)}
                    </span>
                  </Link>
                ))
              )}
            </div>
          </Card>
        )}
        </div>
      </div>
    </div>
  )
}
