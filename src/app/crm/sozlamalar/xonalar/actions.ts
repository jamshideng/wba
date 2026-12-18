'use server'

import { redirect } from 'next/navigation'
import { revalidatePath } from 'next/cache'
import { createClient } from '@/lib/supabase/server'
import { talabRol } from '@/lib/auth'
import { matn, sonOqi, xabarliYol, xatoMatni } from '@/lib/kiritish'

const YOL = '/crm/sozlamalar/xonalar'

/** 0157 — yangi xona. Huquq RLS'da ham: faqat rahbariyat (app_is_admin). */
export async function xonaQosh(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const raqam = sonOqi(fd.get('raqam'))
  const nom = matn(fd.get('nom'))
  const sigim = sonOqi(fd.get('sigim'))
  if (!raqam || raqam < 1) redirect(xabarliYol(YOL, { xato: 'Xona raqamini kiriting.' }))
  if (!nom) redirect(xabarliYol(YOL, { xato: 'Xona nomini kiriting.' }))
  if (!sigim || sigim < 1) redirect(xabarliYol(YOL, { xato: 'Sig‘imni kiriting — nechta o‘quvchi sig‘adi.' }))

  const supabase = await createClient()
  const { error } = await supabase.from('xonalar').insert({ raqam: raqam!, nom: nom!, sigim: sigim! })
  if (error) redirect(xabarliYol(YOL, { xato: xatoMatni(error) }))
  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(YOL, { ok: `${nom} xonasi qo‘shildi.` }))
}

/** Nomi, sig'imi yoki holati. O'chirish yo'q — guruh tarixi buzilmasin. */
export async function xonaSaqla(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const id = sonOqi(fd.get('id'))
  const nom = matn(fd.get('nom'))
  const sigim = sonOqi(fd.get('sigim'))
  const faol = fd.get('faol') === '1'
  if (!id) redirect(YOL)
  if (!nom || !sigim || sigim < 1) redirect(xabarliYol(YOL, { xato: 'Nomi va sig‘imi bo‘sh bo‘lmasin.' }))

  const supabase = await createClient()
  if (!faol) {
    const { count } = await supabase
      .from('groups')
      .select('id', { count: 'exact', head: true })
      .eq('xona_id', id!)
      .eq('holat', 'faol')
    if (count) redirect(xabarliYol(YOL, { xato: `Bu xonada ${count} ta faol guruh bor. Avval ularni boshqa xonaga o‘tkazing.` }))
  }
  const { error } = await supabase
    .from('xonalar')
    .update({ nom: nom!, sigim: sigim!, faol, updated_at: new Date().toISOString() })
    .eq('id', id!)
  if (error) redirect(xabarliYol(YOL, { xato: xatoMatni(error) }))
  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(YOL, { ok: 'Xona saqlandi.' }))
}
