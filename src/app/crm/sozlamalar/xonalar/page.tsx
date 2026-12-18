import Link from 'next/link'
import { talabRol } from '@/lib/auth'
import { createClient } from '@/lib/supabase/server'
import { supabaseSozlanganmi } from '@/lib/supabase/env'
import { Badge, Card, CardHeader } from '@/components/ui'
import { Sarlavha, Ulanmagan } from '@/components/crm'
import { Xabar, kirishKlass } from '@/components/forma'
import { IconArrowLeft } from '@/components/icons'
import { Yuborish } from '@/components/yuborish'
import { xonaQosh, xonaSaqla } from './actions'

export const metadata = { title: 'Xonalar' }
export const dynamic = 'force-dynamic'

/**
 * Dars xonalari (0157): nomi, sig'imi, faol/yopiq. O'chirish yo'q.
 * Guruhga xona guruh formasida biriktiriladi; band bo'lsa baza saqlamaydi.
 */
export default async function Xonalar({
  searchParams,
}: {
  searchParams: Promise<{ ok?: string; xato?: string }>
}) {
  await talabRol('admin', 'direktor', 'manager')
  if (!supabaseSozlanganmi()) return <Ulanmagan nom="Xonalar" />

  const s = await searchParams
  const supabase = await createClient()
  const [{ data: xonalar }, { data: guruhlar }] = await Promise.all([
    supabase.from('xonalar').select('id, raqam, nom, sigim, faol').order('raqam'),
    supabase.from('groups').select('xona_id').eq('holat', 'faol'),
  ])
  const guruhSoni = new Map<number, number>()
  let xonasiz = 0
  for (const g of guruhlar ?? []) {
    if (g.xona_id) guruhSoni.set(g.xona_id, (guruhSoni.get(g.xona_id) ?? 0) + 1)
    else xonasiz++
  }
  const keyingiRaqam = Math.max(0, ...(xonalar ?? []).map((x) => x.raqam)) + 1

  return (
    <div className="flex max-w-3xl flex-col gap-4 px-5 py-5 lg:px-7">
      <Link href="/crm/sozlamalar" className="inline-flex min-h-11 items-center gap-1.5 self-start text-[13px] text-ink-3 hover:text-ink">
        <IconArrowLeft size={16} /> Sozlamalar
      </Link>
      <Sarlavha
        nom="Xonalar"
        izoh={`${(xonalar ?? []).filter((x) => x.faol).length} ta faol xona${xonasiz ? ` · ${xonasiz} ta faol guruhga xona tanlanmagan` : ''}`}
        amal={
          <Link href="/crm/jadval?kun=1" className="text-[13px] font-semibold text-accent hover:text-brand">
            Jadvalda ko‘rish →
          </Link>
        }
      />
      <Xabar ok={s.ok} xato={s.xato} />

      <Card className="flex flex-col">
        <CardHeader title="Xonalar" meta="o‘chirilmaydi — yopib qo‘yiladi" />
        <ul>
          {(xonalar ?? []).map((x) => (
            <li key={x.id} className="border-t border-line-soft px-5 py-3">
              <form action={xonaSaqla} className="flex flex-wrap items-end gap-2">
                <input type="hidden" name="id" value={x.id} />
                <span className="flex min-h-11 w-14 items-center font-[family-name:var(--font-mono)] text-[13px] text-ink-3">
                  {x.raqam}-xona
                </span>
                <label className="flex min-w-40 flex-1 flex-col gap-1 text-[11.5px] text-ink-3">
                  Nomi
                  <input name="nom" required defaultValue={x.nom} className={kirishKlass} />
                </label>
                <label className="flex w-24 flex-col gap-1 text-[11.5px] text-ink-3">
                  Sig‘im
                  <input name="sigim" required inputMode="numeric" defaultValue={x.sigim} className={kirishKlass} />
                </label>
                <label className="flex w-32 flex-col gap-1 text-[11.5px] text-ink-3">
                  Holat
                  <select name="faol" defaultValue={x.faol ? '1' : '0'} className={kirishKlass}>
                    <option value="1">Faol</option>
                    <option value="0">Yopiq</option>
                  </select>
                </label>
                <Badge ton={guruhSoni.get(x.id) ? 'ok' : 'jim'}>{guruhSoni.get(x.id) ?? 0} ta guruh</Badge>
                <Yuborish tur="ikkilamchi">Saqlash</Yuborish>
              </form>
            </li>
          ))}
        </ul>
      </Card>

      <Card className="flex flex-col">
        <CardHeader title="Xona qo‘shish" />
        <form action={xonaQosh} className="flex flex-wrap items-end gap-2 border-t border-line-soft px-5 py-4">
          <label className="flex w-24 flex-col gap-1 text-[11.5px] text-ink-3">
            Raqami
            <input name="raqam" required inputMode="numeric" defaultValue={keyingiRaqam} className={kirishKlass} />
          </label>
          <label className="flex min-w-40 flex-1 flex-col gap-1 text-[11.5px] text-ink-3">
            Nomi
            <input name="nom" required placeholder="Masalan: Paris" className={kirishKlass} />
          </label>
          <label className="flex w-24 flex-col gap-1 text-[11.5px] text-ink-3">
            Sig‘im
            <input name="sigim" required inputMode="numeric" placeholder="10" className={kirishKlass} />
          </label>
          <Yuborish>Qo‘shish</Yuborish>
        </form>
      </Card>
    </div>
  )
}
