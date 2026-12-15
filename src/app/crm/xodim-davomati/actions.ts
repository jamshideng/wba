'use server'

import { redirect } from 'next/navigation'
import { revalidatePath } from 'next/cache'
import { createClient } from '@/lib/supabase/server'
import { talabRol } from '@/lib/auth'
import { matn, xabarliYol, xatoMatni } from '@/lib/kiritish'

const YOL = '/crm/xodim-davomati'

function qaytish(fd: FormData): string {
  const y = String(fd.get('qaytish') ?? '')
  return y.startsWith(YOL) ? y : YOL
}

/** "t:U01" | "p:<uuid>" | "b:5" | "" → bog'lanish ustunlari */
function boglanish(v: string | null) {
  const b = { teacher_id: null as string | null, profile_id: null as string | null, boshqa_xodim_id: null as number | null }
  if (!v) return b
  const [tur, id] = [v.slice(0, 2), v.slice(2)]
  if (tur === 't:' && id) b.teacher_id = id
  else if (tur === 'p:' && id) b.profile_id = id
  else if (tur === 'b:' && /^\d+$/.test(id)) b.boshqa_xodim_id = Number(id)
  return b
}

/** Terminaldagi xodim raqamini saytdagi xodimga bog'lash (0151). */
export async function shaxsQosh(fd: FormData) {
  await talabRol('admin', 'direktor')
  const yol = qaytish(fd)
  const kod = (matn(fd.get('kod')) ?? '').toUpperCase()
  const ism = matn(fd.get('ism'))
  if (!/^WBAX\d{3}$/.test(kod)) redirect(xabarliYol(yol, { xato: 'Raqam WBAX va 3 ta raqam bo‘lsin: WBAX001.' }))
  if (!ism) redirect(xabarliYol(yol, { xato: 'Ismni yozing.' }))

  const supabase = await createClient()
  const { error } = await supabase.from('faceid_shaxs').insert({ kod, ism: ism!.slice(0, 120), faol: true, ...boglanish(matn(fd.get('bog'))) })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))
  revalidatePath(YOL)
  redirect(xabarliYol(yol, { ok: `${kod} qo‘shildi. Endi terminalga shu raqam bilan kiriting.` }))
}

/** O'chirilmaydi — faol/nofaol (ketgan xodim). */
export async function shaxsHolat(fd: FormData) {
  await talabRol('admin', 'direktor')
  const yol = qaytish(fd)
  const kod = matn(fd.get('kod'))
  const faol = fd.get('faol') === '1'
  if (!kod) redirect(yol)
  const supabase = await createClient()
  const { error } = await supabase.from('faceid_shaxs').update({ faol }).eq('kod', kod!)
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))
  revalidatePath(YOL)
  redirect(xabarliYol(yol, { ok: faol ? `${kod} qayta faol.` : `${kod} nofaol qilindi.` }))
}

/** Face ID kechikish taklifi (0153): tasdiqlansa ustoz kechikishiga yoziladi (jarima 0100). */
export async function kechikishHal(fd: FormData) {
  await talabRol('admin', 'direktor', 'qabulxona')
  const yol = qaytish(fd)
  const id = Number(fd.get('id'))
  const tasdiq = fd.get('tasdiq') === '1'
  if (!Number.isInteger(id) || id <= 0) redirect(yol)
  const supabase = await createClient()
  const { data, error } = await supabase.rpc('faceid_kechikish_hal', { p_id: id, p_tasdiq: tasdiq })
  if (error) redirect(xabarliYol(yol, { xato: xatoMatni(error) }))
  revalidatePath(YOL)
  revalidatePath('/crm/ustoz-davomati')
  const javob: Record<string, string> = {
    tasdiqlandi: 'Tasdiqlandi — kechikish Ustozlar davomatiga yozildi.',
    rad: 'Rad etildi.',
    qolda_bor: 'Bu kunga kechikish qo‘lda yozilgan ekan — ikkinchi marta yozilmadi.',
  }
  redirect(xabarliYol(yol, { ok: javob[String(data)] ?? 'Allaqachon ko‘rib chiqilgan.' }))
}
