'use server'

import { redirect } from 'next/navigation'
import { revalidatePath } from 'next/cache'
import { createClient } from '@/lib/supabase/server'
import { talabRol } from '@/lib/auth'
import { matn, sonOqi, xabarliYol, xatoMatni, ichkiYol } from '@/lib/kiritish'

/**
 * 0157 — dars jadvalidan guruh xonasini almashtirish (rahbariyat).
 * Band bo'lsa bazadagi trigger saqlamaydi — xato matni jadvalga qaytadi.
 * Huquq RLS'da ham: groups_admin_write (app_is_admin).
 */
export async function jadvalXonaOzgartir(fd: FormData) {
  await talabRol('admin', 'direktor', 'manager')
  const qaytish = ichkiYol(fd.get('qaytish'))
  const id = matn(fd.get('id'))
  const xonaId = sonOqi(fd.get('xona_id'))
  if (!id) redirect(qaytish)

  const supabase = await createClient()
  const { data: g, error } = await supabase
    .from('groups')
    .update({ xona_id: xonaId })
    .eq('id', id!)
    .select('nom, xonalar(nom)')
    .maybeSingle()
  if (error) redirect(xabarliYol(qaytish, { xato: xatoMatni(error) }))
  if (!g) redirect(xabarliYol(qaytish, { xato: 'Guruh topilmadi yoki o‘zgartirishga huquq yo‘q.' }))

  const x = (g as unknown as { nom: string; xonalar: { nom: string } | null })
  revalidatePath('/crm', 'layout')
  redirect(xabarliYol(qaytish, { ok: x.xonalar ? `${x.nom} → ${x.xonalar.nom} xonasi` : `${x.nom}: xona olib tashlandi` }))
}
