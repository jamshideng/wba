'use server'

import { redirect } from 'next/navigation'
import { revalidatePath } from 'next/cache'
import { createClient } from '@/lib/supabase/server'
import { talabRol } from '@/lib/auth'
import { matn, sanaOqi, sonOqi, summaOqi, telefonOqi, xabarliYol, xatoMatni, ichkiYol } from '@/lib/kiritish'
import { KETISH_IZOH_TALABI, ketishIzohiYaroqli } from '@/lib/reyting'
import { pul } from '@/lib/format'

/**
 * Chegirma maydonlari — Qatnashuvdagidek ikki bosqich.
 * "Necha oy" bo'sh qolsa bosqich muddatsiz (bazada NULL).
 */
function chegirma(fd: FormData): Record<string, unknown> {
  const c1 = matn(fd.get('chegirma_summa')) ? summaOqi(fd.get('chegirma_summa')) ?? 0 : 0
  const c2 = matn(fd.get('chegirma2_summa')) ? summaOqi(fd.get('chegirma2_summa')) ?? 0 : 0
  return {
    chegirma_summa: c1,
    chegirma_oy: sonOqi(fd.get('chegirma_oy')) ?? '',
    chegirma2_summa: c2,
    chegirma2_oy: sonOqi(fd.get('chegirma2_oy')) ?? '',
    chegirma_sabab: matn(fd.get('chegirma_sabab')) ?? '',
  }
}

/** Uchala telefonni tekshiradi. Noto'g'ri bo'lsa — qaysi biri ekanini aytadi. */
function telefonlar(fd: FormData): { ota_tel: string | null; ona_tel: string | null; shaxsiy_tel: string | null } | string {
  const ota = telefonOqi(fd.get('ota_tel'))
  const ona = telefonOqi(fd.get('ona_tel'))
  const shax = telefonOqi(fd.get('shaxsiy_tel'))
  if (ota === undefined) return 'Ota telefoni noto‘g‘ri. Masalan: 90 123 45 67'
  if (ona === undefined) return 'Ona telefoni noto‘g‘ri. Masalan: 90 123 45 67'
  if (shax === undefined) return 'Shaxsiy telefon noto‘g‘ri. Masalan: 90 123 45 67'
  return { ota_tel: ota, ona_tel: ona, shaxsiy_tel: shax }
}

export async function oquvchiQosh(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const forma = '/crm/oquvchilar/yangi'

  const ismi = matn(fd.get('ismi'))
  const familiya = matn(fd.get('familiya'))
  if (!ismi) redirect(xabarliYol(forma, { xato: 'Ismni yozing.' }))

  const tel = telefonlar(fd)
  if (typeof tel === 'string') redirect(xabarliYol(forma, { xato: tel }))

  // Birinchi tanlangan guruh asosiy (chegirma shunga), qolganlari qo'shimcha (0109)
  const guruhlar = ['', '_2', '_3']
    .map((q) => ({ group_id: matn(fd.get(`group_id${q}`)) ?? '', boshlandi: sanaOqi(fd.get(q ? `boshlandi${q}` : 'boshlandi')) ?? '' }))
    .filter((g) => g.group_id)
  if (new Set(guruhlar.map((g) => g.group_id)).size !== guruhlar.length) {
    redirect(xabarliYol(forma, { xato: 'Bitta guruh ikki marta tanlangan.' }))
  }
  const [asosiy, ...qoshimcha] = guruhlar

  const supabase = await createClient()
  const { data: id, error } = await supabase.rpc('oquvchi_qosh', {
    p: {
      fish: [ismi, familiya].filter(Boolean).join(' '),
      tugilgan_sana: sanaOqi(fd.get('tugilgan_sana')) ?? '',
      ...tel,
      izoh: matn(fd.get('izoh')) ?? '',
      group_id: asosiy?.group_id ?? '',
      boshlandi: asosiy?.boshlandi ?? '',
      qoshimcha_guruhlar: qoshimcha,
      ...chegirma(fd),
    },
  })

  if (error) redirect(xabarliYol(forma, { xato: xatoMatni(error) }))

  // oquvchi_qosh to'liq nom oladi; ism va familiya alohida shu yerda yoziladi (0106)
  const { error: ismXato } = await supabase.from('students').update({ ismi: ismi!, familiya }).eq('id', id as string)

  revalidatePath('/crm', 'layout')
  if (ismXato) redirect(xabarliYol(`/crm/oquvchilar/${id}/tahrir`, { xato: `O‘quvchi qo‘shildi, lekin familiya saqlanmadi: ${xatoMatni(ismXato)}` }))
  redirect(xabarliYol(`/crm/oquvchilar/${id}`, { ok: `O‘quvchi qo‘shildi: ${id}` }))
}

export async function oquvchiTahrir(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const id = matn(fd.get('id'))
  if (!id) redirect('/crm/oquvchilar')
  const forma = `/crm/oquvchilar/${id}/tahrir`

  const ismi = matn(fd.get('ismi'))
  if (!ismi) redirect(xabarliYol(forma, { xato: 'Ismni yozing.' }))

  const tel = telefonlar(fd)
  if (typeof tel === 'string') redirect(xabarliYol(forma, { xato: tel }))

  const holat = (['faol', 'tanaffus', 'ketgan'] as const).find((h) => h === fd.get('holat'))
  if (!holat) redirect(xabarliYol(forma, { xato: 'Holatni tanlang.' }))

  const supabase = await createClient()
  const { error } = await supabase
    .from('students')
    .update({
      ismi: ismi!,
      familiya: matn(fd.get('familiya')),
      tugilgan_sana: sanaOqi(fd.get('tugilgan_sana')),
      ...tel,
      izoh: matn(fd.get('izoh')),
      holat: holat!,
      // Tanaffusda bo'lmasa baza o'zi tozalaydi (0046 trigger)
      qaytish_sana: holat === 'tanaffus' ? sanaOqi(fd.get('qaytish_sana')) : null,
      tanaffus_sabab: holat === 'tanaffus' ? matn(fd.get('tanaffus_sabab')) : null,
      // Guruhi yo'q o'quvchida qo'shilgan sana to'g'ridan-to'g'ri (guruhi bor bo'lsa — 0090 o'zi qo'yadi)
      ...(fd.has('qoshilgan_sana') && sanaOqi(fd.get('qoshilgan_sana')) ? { qoshilgan_sana: sanaOqi(fd.get('qoshilgan_sana'))! } : {}),
    })
    .eq('id', id!)

  if (error) redirect(xabarliYol(forma, { xato: xatoMatni(error) }))

  // Guruhga qo'shilgan sanalar — faqat o'zgarganlari (0090)
  let sanaOzgardi = 0
  for (const [kalit, qiymat] of fd.entries()) {
    if (!kalit.startsWith('sana_')) continue
    const eid = kalit.slice(5)
    const yangi = sanaOqi(qiymat)
    if (!yangi || yangi === matn(fd.get(`eski_${eid}`))) continue
    const { error: e } = await supabase.rpc('qoshilgan_sana_ozgartir', { p_enrollment: eid, p_sana: yangi })
    if (e) {
      revalidatePath('/crm', 'layout')
      redirect(xabarliYol(forma, { xato: `Ma’lumot saqlandi, lekin qo‘shilgan sana o‘zgarmadi: ${xatoMatni(e)}` }))
    }
    sanaOzgardi++
  }

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(`/crm/oquvchilar/${id}`, {
    ok: sanaOzgardi ? 'Ma’lumot saqlandi. Qo‘shilgan sana o‘zgardi — oylik hisob qayta yozildi.' : 'Ma’lumot saqlandi.',
  }))
}

export async function guruhgaBiriktir(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const groupId = matn(fd.get('group_id'))
  const yol = `/crm/oquvchilar/${studentId}`

  if (!studentId) redirect('/crm/oquvchilar')
  if (!groupId) redirect(xabarliYol(yol, { xato: 'Guruhni tanlang.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('guruhga_biriktir', {
    p_student: studentId!,
    p_group: groupId!,
    p_boshlandi: sanaOqi(fd.get('boshlandi')),
    p_chegirma: chegirma(fd),
  })

  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Guruhga biriktirildi. Oylar hisobi yozildi.' }))
}

/**
 * Guruhga qo'shilgan sanani o'zgartirish (0090). Oylik hisob bazada qayta
 * yoziladi: yangi sanadan oldingi oylar olinadi, yetishmagani qo'shiladi.
 */
export async function qoshilganSanaOzgartir(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')
  const sana = sanaOqi(fd.get('sana'))
  if (!sana) redirect(xabarliYol(yol, { xato: 'Qo‘shilgan sanani tanlang.' }))

  const supabase = await createClient()
  const { data, error } = await supabase.rpc('qoshilgan_sana_ozgartir', {
    p_enrollment: enrollmentId!,
    p_sana: sana!,
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  const n = (data ?? {}) as { olindi?: number; qoshildi?: number }
  const hisob = [
    n.qoshildi ? `${n.qoshildi} oy hisobga qo‘shildi` : '',
    n.olindi ? `${n.olindi} oy hisobdan olindi` : '',
  ].filter(Boolean).join(', ')
  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: `Qo‘shilgan sana o‘zgartirildi.${hisob ? ` ${hisob}.` : ''}` }))
}

/**
 * Shu fan ichida guruhni sana bilan almashtirish (0074). Sanagacha tarix
 * eski guruhda qoladi; o'tish oyining hisobi va to'lovi yangi guruhniki.
 */
export async function guruhAlmashtir(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const groupId = matn(fd.get('group_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')
  if (!groupId) redirect(xabarliYol(yol, { xato: 'Yangi guruhni tanlang.' }))
  const sana = sanaOqi(fd.get('sana'))
  if (!sana) redirect(xabarliYol(yol, { xato: 'O‘tish sanasini tanlang.' }))

  const supabase = await createClient()
  const { data, error } = await supabase.rpc('guruh_almashtir', {
    p_enrollment: enrollmentId!,
    p_group: groupId!,
    p_sana: sana!,
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  const n = (data ?? {}) as { davomat?: number; davomat_qoldi?: number; tolovlar?: number }
  const qoshimcha = [
    n.tolovlar ? `${n.tolovlar} ta to‘lov` : '',
    n.davomat ? `${n.davomat} ta davomat` : '',
  ].filter(Boolean).join(', ')
  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, {
    ok: `Guruh almashtirildi.${qoshimcha ? ` Yangi guruhga o‘tdi: ${qoshimcha}.` : ''}${n.davomat_qoldi ? ` ${n.davomat_qoldi} ta davomat yangi guruhda dars kuni bo‘lmagani uchun eski guruhda qoldi.` : ''}`,
  }))
}

export async function guruhdanChiqar(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')

  const supabase = await createClient()
  const { data, error } = await supabase.rpc('guruhdan_chiqar', {
    p_enrollment: enrollmentId!,
    p_sana: sanaOqi(fd.get('sana')),
  })

  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  // 0132: oxirgi faol fan bo'lsa o'quvchi ham arxivga o'tadi
  const arxiv = data === 'oquvchi' ? ' Boshqa faol fani yo‘q — o‘quvchi arxivga o‘tdi.' : ''
  redirect(xabarliYol(yol, { ok: `Guruhdan chiqarildi. Keyingi oylar hisobdan olindi.${arxiv}` }))
}

/**
 * Chegirmani istalgan vaqtda o'zgartirish. Hamma oylar qayta
 * hisoblanadi — Sheets formulasi ham shunday qiladi (0014).
 */
export async function chegirmaOzgartir(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')

  const supabase = await createClient()
  const { data: soni, error } = await supabase.rpc('chegirma_ozgartir', {
    p_enrollment: enrollmentId!,
    p: chegirma(fd),
  })

  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: `Chegirma saqlandi. ${soni ?? 0} oyning hisobi qayta hisoblandi.` }))
}

/**
 * Tuzatish — shu oy uchun aniq summani ayirish (Sheets "Tuzatishlar",
 * 0029). Sababli kelmagan darslar yoki oy o'rtasida boshlagan bola.
 * Faqat admin va direktor; bazada ham tekshiriladi.
 */
export async function tuzatishQosh(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')

  const davr = matn(fd.get('davr'))
  const summa = summaOqi(fd.get('summa'))
  const sabab = matn(fd.get('sabab'))
  if (!davr || !/^\d{4}-(0[1-9]|1[0-2])$/.test(davr)) redirect(xabarliYol(yol, { xato: 'Oyni tanlang.' }))
  if (!summa) redirect(xabarliYol(yol, { xato: 'Ayiriladigan summani yozing. Masalan: 150000 yoki 150.' }))
  if (!sabab) redirect(xabarliYol(yol, { xato: 'Sababini yozing — masalan: oy o‘rtasida boshladi.' }))

  const supabase = await createClient()
  // 0147: shu oyda dars bo'yicha tuzatish bo'lsa — kelmagan dars ikki marta berilmasin
  const { count: darslarSoni } = await supabase
    .from('tuzatishlar')
    .select('id', { count: 'exact', head: true })
    .eq('enrollment_id', enrollmentId!)
    .eq('davr', davr!)
    .eq('turi', 'darslar')
    .eq('bekor', false)
  if ((darslarSoni ?? 0) > 0 && fd.get('tekshirdim') !== '1') {
    redirect(xabarliYol(yol, { xato: 'Bu oyda dars bo‘yicha tuzatish bor — “Tekshirdim, ikki marta emas” belgisini qo‘ying.' }))
  }
  const { error } = await supabase.rpc('tuzatish_qosh', {
    p_enrollment: enrollmentId!,
    p_davr: davr!,
    p_summa: summa!,
    p_sabab: sabab!,
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: `Qayta hisob yozildi: ${davr} oyidan ${pul(summa!)} so‘m ayirildi.` }))
}

export type TuzatishDarsHolati = 'keldi' | 'kelmadi' | 'belgilanmagan' | 'ayirilgan' | 'otilmagan'
export type TuzatishOyna = {
  enrollment_id: string
  davr: string
  oylik: number | null
  tuzatish_jami: number
  /** hisob-fakturaning hozirgi summasi (tuzatishlardan keyin) */
  qoldiq: number
  /** shu oy uchun to'langan (naqd qaytarishlar ayirilgan) */
  tolangan: number
  /** o'quvchining umumiy ortiqcha balansi — Σ to'lovlar − Σ hisob-fakturalar (barcha oylar) */
  balans: number
  n: number
  bir_dars: number | null
  qulf: boolean
  darslar: { lesson_id: string | null; sana: string; zamena: boolean; holat: TuzatishDarsHolati; tuzatish_id: number | null }[]
  qolda: { id: number; summa: number; sabab: string; sana: string }[]
}

/** 0147: tuzatish oynasi — oy darslari va holati (rahbariyat; bazada ham tekshiriladi) */
export async function tuzatishOynaOl(enrollmentId: string, davr: string): Promise<{ data?: TuzatishOyna; xato?: string }> {
  await talabRol('admin', 'direktor', 'manager')
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(davr)) return { xato: 'Oy noto‘g‘ri.' }
  const supabase = await createClient()
  const { data, error } = await supabase.rpc('tuzatish_oyna', { p_enrollment: enrollmentId, p_davr: davr })
  if (error) return { xato: xatoMatni(error) }
  return { data: data as unknown as TuzatishOyna }
}

/** 0147: tanlangan kelmagan darslar — summa bazada hisoblanadi */
export async function tuzatishDarslarQosh(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')

  const davr = matn(fd.get('davr'))
  const darslar = fd.getAll('dars').map(String).filter((x) => /^[0-9a-f-]{36}$/.test(x))
  const qaytarish = fd.get('qaytarish') === 'naqd' ? 'naqd' : 'keyingi_oy'
  if (!davr || !/^\d{4}-(0[1-9]|1[0-2])$/.test(davr)) redirect(xabarliYol(yol, { xato: 'Oyni tanlang.' }))
  if (darslar.length === 0) redirect(xabarliYol(yol, { xato: 'Kamida bitta kelmagan darsni tanlang.' }))

  const supabase = await createClient()
  const { data, error } = await supabase.rpc('tuzatish_darslar_qosh', {
    p_enrollment: enrollmentId!,
    p_davr: davr!,
    p_darslar: darslar,
    p_izoh: matn(fd.get('izoh')),
    p_qaytarish: qaytarish,
    p_tekshirdim: fd.get('tekshirdim') === '1',
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  const r = data as unknown as { summa: number; darslar: number; kutilmoqda: boolean; qaytarildi: number }
  revalidatePath('/crm', 'layout')
  redirect(
    xabarliYol(yol, {
      ok:
        `Qayta hisob yozildi: ${r.darslar} dars, ${pul(r.summa)} so‘m ayirildi` +
        (qaytarish === 'naqd'
          ? ` — ${pul(r.qaytarildi)} so‘m naqd qaytarildi, direktorga xabar ketdi.`
          : '.') +
        (r.kutilmoqda ? ' Oylik qulflangan: ustoz qismi direktor qarorini kutadi.' : ''),
    }),
  )
}

export async function tuzatishBekor(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const studentId = matn(fd.get('student_id'))
  const id = sonOqi(fd.get('id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !id) redirect('/crm/oquvchilar')

  const supabase = await createClient()
  const { error } = await supabase.rpc('tuzatish_bekor', { p_id: id!, p_sabab: matn(fd.get('sabab')) })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Qayta hisob bekor qilindi — o‘sha oy qayta hisoblandi.' }))
}

/** Tuzatishni tahrirlash (0120): summa va sabab, o'sha oy qayta hisoblanadi. */
export async function tuzatishTahrir(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const studentId = matn(fd.get('student_id'))
  const id = sonOqi(fd.get('id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !id) redirect('/crm/oquvchilar')
  const summa = summaOqi(fd.get('summa'))
  if (!summa) redirect(xabarliYol(yol, { xato: 'Summa noto‘g‘ri. Masalan: 150000 yoki 150 ming.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('tuzatish_tahrir', { p_id: id!, p_summa: summa!, p_sabab: matn(fd.get('sabab')) ?? '' })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Qayta hisob o‘zgartirildi — o‘sha oy qayta hisoblandi.' }))
}

/** VIP — to'lamaydi, lekin faol hisobda (0030). Faqat admin va direktor. */
export async function vipOzgartir(fd: FormData) {
  await talabRol('admin', 'direktor')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')

  const vip = fd.get('vip') === '1'
  const dan = matn(fd.get('dan'))
  const supabase = await createClient()
  const { error } = await supabase.rpc('vip_ozgartir', { p_enrollment: enrollmentId!, p_vip: vip, p_dan: vip ? dan : null })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: vip ? `VIP qilindi${dan ? ` (${dan} dan)` : ''} — o‘sha oylardan hisob 0.` : 'VIP olib tashlandi — oylar qayta hisoblandi.' }))
}

/** Arxivga — hamma guruhdan chiqariladi, qarzi saqlanadi, shu ID bilan qaytariladi. */
export async function oquvchiArxivla(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId) redirect('/crm/oquvchilar')

  // 0083 — sabab ro'yxatdan majburiy; "Boshqa" bo'lsa izoh ham
  const turi = matn(fd.get('turi'))
  if (!turi) redirect(xabarliYol(yol, { xato: 'Ketish sababini tanlang.' }))
  // 0138 — izoh ham majburiy: kamida 3 so'z va 15 belgi
  if (!ketishIzohiYaroqli(matn(fd.get('sabab')))) redirect(xabarliYol(yol, { xato: `${KETISH_IZOH_TALABI}.` }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('oquvchi_arxivla', {
    p_student: studentId!,
    p_sana: sanaOqi(fd.get('sana')),
    p_sabab: matn(fd.get('sabab')),
    p_turi: turi,
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Arxivga o‘tkazildi. Qarzi saqlanadi; qaytarish — shu sahifadan.' }))
}

/** Xato kiritilgan o'quvchini butunlay o'chirish (0109). To'siq va huquq bazada tekshiriladi. */
export async function oquvchiXatoOchir(fd: FormData) {
  await talabRol('admin', 'direktor')
  const studentId = matn(fd.get('student_id'))
  if (!studentId) redirect('/crm/oquvchilar')
  const yol = `/crm/oquvchilar/${studentId}`

  if (matn(fd.get('tasdiq'))?.toUpperCase() !== studentId) {
    redirect(xabarliYol(yol, { xato: `Tasdiqlash uchun ${studentId} deb yozing.` }))
  }

  const supabase = await createClient()
  const { error } = await supabase.rpc('oquvchi_xato_ochir', { p_student: studentId!, p_sabab: matn(fd.get('sabab')) ?? '' })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol('/crm/oquvchilar', { ok: `${studentId} o‘chirildi.` }))
}

/** Arxivdan qaytarish ustasi (0120): faol + tanlangan guruhga shu kundan, chegirmasi bilan. */
export async function oquvchiQaytar(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  if (!studentId) redirect('/crm/oquvchilar')
  const yol = `/crm/oquvchilar/${studentId}`
  const guruh = matn(fd.get('group_id'))
  const sanaQ = sanaOqi(fd.get('boshlandi'))
  if (guruh && !sanaQ) redirect(xabarliYol(`${yol}/qaytarish`, { xato: 'Qaysi kundan — sanani tanlang.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('oquvchi_qaytar', {
    p_student: studentId!,
    p_group: guruh,
    p_sana: sanaQ,
    p_chegirma: chegirma(fd),
    p_shu_oy: matn(fd.get('shu_oy')) ? summaOqi(fd.get('shu_oy')) : null,
  })
  if (error) redirect(xabarliYol(`${yol}/qaytarish`, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: guruh ? 'Arxivdan qaytarildi va guruhga qo‘shildi. Oylar hisobi yozildi.' : 'Arxivdan qaytarildi (guruhsiz).' }))
}

export async function oquvchiArxivdan(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId) redirect('/crm/oquvchilar')

  const supabase = await createClient()
  const { error } = await supabase.rpc('oquvchi_arxivdan', { p_student: studentId! })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Arxivdan qaytarildi (shu ID bilan). Endi guruhga biriktiring.' }))
}

/** Bitta fanni arxivga (0124) — qolgan fanlari faol qoladi; oxirgi fan bo'lsa o'quvchi ham arxivga. */
export async function fanArxivla(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const turi = matn(fd.get('turi'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')
  if (!turi) redirect(xabarliYol(yol, { xato: 'Ketish sababini tanlang.' }))
  if (!ketishIzohiYaroqli(matn(fd.get('izoh')))) redirect(xabarliYol(yol, { xato: `${KETISH_IZOH_TALABI}.` }))

  const supabase = await createClient()
  const { data, error } = await supabase.rpc('fan_arxivla', {
    p_enrollment: enrollmentId!,
    p_sana: sanaOqi(fd.get('sana')),
    p_turi: turi!,
    p_izoh: matn(fd.get('izoh')),
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, {
    ok: data === 'oquvchi'
      ? 'Fan arxivga o‘tkazildi. Bu oxirgi fani edi — o‘quvchi ham arxivga o‘tdi. Qarzi saqlanadi.'
      : 'Fan arxivga o‘tkazildi. Qolgan fanlari faol; shu fanning keyingi oylari hisobdan olindi.',
  }))
}

/**
 * Arxivdagi fanni qayta o'qish (0124): shu fanning faol guruhiga, tanlangan kundan.
 * Ketgan oyida qaytsa — shu oy uchun summa qo'lda (shu_oy), oy ikki marta hisoblanmaydi.
 * O'quvchi butunlay arxivda bo'lsa — faol bo'ladi.
 */
export async function fanQayta(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const enrollmentId = matn(fd.get('enrollment_id'))
  const guruh = matn(fd.get('group_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !enrollmentId) redirect('/crm/oquvchilar')
  if (!guruh) redirect(xabarliYol(yol, { xato: 'Guruhni tanlang.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('fan_qayta', {
    p_enrollment: enrollmentId!,
    p_group: guruh!,
    p_sana: sanaOqi(fd.get('sana')),
    p_chegirma: chegirma(fd),
    p_shu_oy: matn(fd.get('shu_oy')) ? summaOqi(fd.get('shu_oy')) : null,
    p_izoh: matn(fd.get('izoh')),
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Fan qayta ochildi: yangi yozilish tanlangan kundan, hisob yozildi.' }))
}

/** Arxivdagi fanga ketish sababini qo'yish yoki o'zgartirish (0124) */
export async function fanKetishSababiBelgila(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const enrollmentId = matn(fd.get('enrollment_id'))
  const turi = matn(fd.get('turi'))
  const y = ichkiYol(fd.get('qaytish'))
  const orqaga = y.startsWith('/crm/') ? y : '/crm/arxiv'
  if (!enrollmentId || !turi) redirect(xabarliYol(orqaga, { xato: 'Sababni tanlang.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('fan_ketish_sababi_belgila', { p_enrollment: enrollmentId!, p_turi: turi!, p_izoh: matn(fd.get('izoh')) })
  if (error) redirect(xabarliYol(orqaga, { xato: xatoMatni(error) }))
  revalidatePath('/crm/arxiv')
  revalidatePath('/crm/oquvchilar/ketish')
  redirect(xabarliYol(orqaga, { ok: 'Sabab saqlandi.' }))
}

/** Arxivdagi o'quvchiga ketish sababini qo'yish yoki o'zgartirish (0083) */
export async function ketishSababiBelgila(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const studentId = matn(fd.get('student_id'))
  const turi = matn(fd.get('turi'))
  const y = ichkiYol(fd.get('qaytish'))
  const orqaga = y.startsWith('/crm/') ? y : '/crm/arxiv'
  if (!studentId || !turi) redirect(xabarliYol(orqaga, { xato: 'Sababni tanlang.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('ketish_sababi_belgila', { p_student: studentId!, p_turi: turi!, p_izoh: matn(fd.get('izoh')) })
  if (error) redirect(xabarliYol(orqaga, { xato: xatoMatni(error) }))
  revalidatePath('/crm/arxiv')
  revalidatePath('/crm/oquvchilar/ketish')
  redirect(xabarliYol(orqaga, { ok: 'Sabab saqlandi.' }))
}

/** Muzlatish (0149): to'lovi bor, sababli kelmayotgan o'quvchi — guruhdagi o'qishi dan–gacha to'xtaydi. */
export async function muzlatishQosh(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const studentId = matn(fd.get('student_id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId) redirect('/crm/oquvchilar')
  const enrollment = matn(fd.get('enrollment_id'))
  const dan = sanaOqi(fd.get('dan'))
  const gacha = sanaOqi(fd.get('gacha'))
  const sabab = matn(fd.get('sabab'))
  if (!enrollment || !dan || !gacha || !sabab) redirect(xabarliYol(yol, { xato: 'Muzlatish uchun sanalar va sababni kiriting.' }))

  const supabase = await createClient()
  const { error } = await supabase.rpc('muzlatish_qosh', {
    p_enrollment: enrollment!,
    p_dan: dan!,
    p_gacha: gacha!,
    p_sabab: sabab!,
    p_izoh: matn(fd.get('izoh')),
  })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: 'Muzlatildi. Shu kunlardagi darslar puli oy tugagach keyingi oyga o‘tadi.' }))
}

/** Muzlatishni muddatidan oldin tugatish (o'quvchi qaytdi) yoki bekor qilish. */
export async function muzlatishOzgartir(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const studentId = matn(fd.get('student_id'))
  const id = sonOqi(fd.get('id'))
  const yol = `/crm/oquvchilar/${studentId}`
  if (!studentId || !id) redirect('/crm/oquvchilar')

  const supabase = await createClient()
  const bekor = fd.get('amal') === 'bekor'
  const { error } = bekor
    ? await supabase.rpc('muzlatish_bekor', { p_id: id!, p_sabab: matn(fd.get('sabab')) })
    : await supabase.rpc('muzlatish_tugat', { p_id: id!, p_qaytdi: sanaOqi(fd.get('qaytdi')) })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))

  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(yol, { ok: bekor ? 'Muzlatish bekor qilindi.' : 'Muzlatish tugatildi — o‘quvchi qaytdi.' }))
}
