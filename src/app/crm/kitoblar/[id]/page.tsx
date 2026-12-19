import Link from 'next/link'
import { notFound, redirect } from 'next/navigation'
import { talabProfil, getUstoz, adminmi } from '@/lib/auth'
import { createClient } from '@/lib/supabase/server'
import { supabaseSozlanganmi } from '@/lib/supabase/env'
import { Card, Empty, Badge, Button, Stat } from '@/components/ui'
import { Ulanmagan } from '@/components/crm'
import { Xabar, kirishKlass } from '@/components/forma'
import { bugunToshkent, guruhUstozsiz, sana } from '@/lib/format'
import { kirimBekor, kirimQosh, kirimTahrir, kitobHolati, kitobOchir, kitobSanoq, kitobTahrir } from '../actions'
import { FanTanlash, Muqova, YOL, vaqtMatni, type Qoldiq } from '../umumiy'

export const metadata = { title: 'Kitob' }
export const dynamic = 'force-dynamic'

/*
 * 0159 — bitta kitob sahifasi (katalogda kartani bosganda).
 * Hamma ko'radi: nechta bor, nechta bo'sh. Ustoz — "Buyurtma berish".
 * Rahbariyat (direktor, admin, manager): qo'lda sanoq (omborda haqiqatda nechta),
 * kirim, kimda turgani, tarix, kitob ma'lumotlari.
 */

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

type KirimQator = {
  id: string; sana: string; soni: number; izoh: string | null; created_at: string
  bekor: boolean; bekor_sabab: string | null; tahrir_vaqt: string | null; profiles: { ism: string | null } | null
}
type TuzatishQator = {
  id: string; farq: number; oldin: number; keyin: number; sabab: string; created_at: string; profiles: { ism: string | null } | null
}
type BuyurtmaQator = {
  id: string; kod: string; teacher_id: string | null; group_id: string | null; holat: string
  created_at: string; berildi_vaqt: string | null
  kitob_buyurtma_oquvchilar: { student_id: string; holat: string; students: { fish: string } | null }[]
}

export default async function KitobSahifa({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>
  searchParams: Promise<{ ok?: string; xato?: string }>
}) {
  const profil = await talabProfil()
  if (!supabaseSozlanganmi()) return <Ulanmagan nom="Kitoblar" />
  const admin = adminmi(profil.asl_rol ?? profil.rol)
  const ustoz = await getUstoz()
  if (!admin && !ustoz) redirect('/crm')

  const { id } = await params
  if (!UUID.test(id)) notFound()
  const s = await searchParams

  const supabase = await createClient()
  const [{ data: qoldiqXom }, { data: kitobXom }, { data: fanlar }] = await Promise.all([
    supabase.rpc('kitob_qoldiq'),
    supabase.from('kitoblar').select('id, rasm_url').eq('id', id).maybeSingle(),
    supabase.from('subjects').select('id, nom').order('tartib'),
  ])
  const q = ((qoldiqXom ?? []) as Qoldiq[]).find((r) => r.kitob_id === id)
  if (!q || (!admin && q.holat !== 'faol')) notFound()
  const fanRoyxat = (fanlar ?? []) as { id: string; nom: string }[]
  const fanNomi = (q.subject_id && fanRoyxat.find((f) => f.id === q.subject_id)?.nom) || 'Fan ko‘rsatilmagan'
  const bu = `${YOL}/${id}`

  return (
    <div className="flex flex-col gap-4 px-5 py-5 lg:px-7">
      <Link href={`${YOL}?tab=katalog`} className="inline-flex min-h-11 w-fit items-center text-[13px] font-semibold text-ink-3 hover:text-brand">
        ← Katalog
      </Link>
      <Xabar ok={s.ok} xato={s.xato} />

      <Card className="flex flex-wrap items-start gap-4 p-4">
        <Muqova url={kitobXom?.rasm_url as string | null | undefined} nom={q.nom} klass="h-32 w-24 shrink-0" />
        <div className="flex min-w-0 flex-1 flex-col gap-1.5">
          <h1 className="text-[20px] leading-tight font-bold">{q.nom}</h1>
          <span className="text-[13px] text-ink-3">{fanNomi}{q.izoh ? ` · ${q.izoh}` : ''}</span>
          <span className="flex flex-wrap gap-1.5">
            <Badge ton={q.holat === 'faol' ? 'ok' : 'jim'}>{q.holat === 'faol' ? 'Faol' : 'Arxiv'}</Badge>
            <Badge ton={q.bosh > 0 ? 'ok' : 'jim'}>{q.bosh > 0 ? `Bo‘sh: ${q.bosh} ta` : 'Bo‘sh kitob yo‘q'}</Badge>
          </span>
          {ustoz && q.holat === 'faol' && (
            <div className="pt-1">
              {q.bosh > 0 ? (
                <Button href={`${YOL}?tab=buyurtma&kitob=${id}`}>Buyurtma berish</Button>
              ) : (
                <span className="text-[12.5px] text-ink-3">Omborda qolmagan — adminga ayting.</span>
              )}
            </div>
          )}
        </div>
      </Card>

      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Stat label="Omborda" value={q.omborda} />
        <Stat label="Bo‘sh (buyurtma uchun)" value={Math.max(q.bosh, 0)} />
        <Stat label="Band (kutilmoqda)" value={q.band} />
        <Stat label="O‘quvchilarda" value={q.berilgan} />
      </div>
      <p className="-mt-1 text-[12px] text-ink-3">
        Jami kelgan {q.kelgan} ta
        {q.tuzatish ? ` · sanoq bo‘yicha ${q.tuzatish > 0 ? '+' : ''}${q.tuzatish}` : ''}
        {q.qaytarilgan ? ` · qaytgan ${q.qaytarilgan}` : ''}. Omborda = kelgan {q.tuzatish ? '± sanoq ' : ''}− o‘quvchilarga berilgan.
      </p>

      {admin && <RahbariyatQismi q={q} bu={bu} fanlar={fanRoyxat} />}
    </div>
  )
}

/* ------------------------------------------------------------ */

async function RahbariyatQismi({ q, bu, fanlar }: { q: Qoldiq; bu: string; fanlar: { id: string; nom: string }[] }) {
  const supabase = await createClient()
  const [{ data: kirimXom }, { data: tuzXom }, { data: buyXom }, { data: ustozlar }, { data: guruhlar }] = await Promise.all([
    supabase
      .from('kitob_kirim')
      .select('id, sana, soni, izoh, created_at, bekor, bekor_sabab, tahrir_vaqt, profiles:kiritdi(ism)')
      .eq('kitob_id', q.kitob_id)
      .order('sana', { ascending: false })
      .order('created_at', { ascending: false })
      .limit(100),
    supabase
      .from('kitob_tuzatish')
      .select('id, farq, oldin, keyin, sabab, created_at, profiles:kiritdi(ism)')
      .eq('kitob_id', q.kitob_id)
      .order('created_at', { ascending: false })
      .limit(100),
    supabase
      .from('kitob_buyurtmalar')
      .select('id, kod, teacher_id, group_id, holat, created_at, berildi_vaqt, kitob_buyurtma_oquvchilar(student_id, holat, students(fish))')
      .eq('kitob_id', q.kitob_id)
      .in('holat', ['berildi', 'kutilmoqda'])
      .order('created_at', { ascending: false })
      .limit(300),
    supabase.from('teachers').select('id, ism'),
    supabase.from('groups').select('id, nom'),
  ])
  const kirimlar = (kirimXom ?? []) as unknown as KirimQator[]
  const tuzatishlar = (tuzXom ?? []) as unknown as TuzatishQator[]
  const buyurtmalar = (buyXom ?? []) as unknown as BuyurtmaQator[]
  const ustozNomi = new Map((ustozlar ?? []).map((u) => [u.id as string, u.ism as string]))
  const guruhNomi = new Map((guruhlar ?? []).map((g) => [g.id as string, g.nom as string]))

  const kimda = buyurtmalar
    .filter((b) => b.holat === 'berildi')
    .flatMap((b) => (b.kitob_buyurtma_oquvchilar ?? []).filter((o) => o.holat === 'faol').map((o) => ({ b, o })))
    .sort((x, y) => (x.o.students?.fish ?? '').localeCompare(y.o.students?.fish ?? '', 'uz'))
  const kutilmoqda = buyurtmalar.filter((b) => b.holat === 'kutilmoqda')
  const harakatsiz = q.kelgan === 0 && q.berilgan === 0 && q.band === 0 && q.qaytarilgan === 0 && tuzatishlar.length === 0 && kirimlar.length === 0

  const tarix = [
    ...kirimlar.map((k) => ({ tur: 'kirim' as const, vaqt: k.created_at, k })),
    ...tuzatishlar.map((t) => ({ tur: 'sanoq' as const, vaqt: t.created_at, t })),
  ].sort((a, b) => b.vaqt.localeCompare(a.vaqt))

  const ustozGuruh = (b: BuyurtmaQator) =>
    [b.teacher_id ? ustozNomi.get(b.teacher_id) ?? b.teacher_id : null, b.group_id ? guruhUstozsiz(guruhNomi.get(b.group_id) ?? b.group_id) : null]
      .filter(Boolean)
      .join(' · ')

  return (
    <>
      {/* 1. Qo'lda sanoq */}
      <Card className="flex flex-col gap-3 border-accent-line! bg-accent-soft! p-4">
        <div className="flex flex-col gap-0.5">
          <h2 className="text-[15px] font-semibold">Qoldiqni to‘g‘rilash</h2>
          <p className="text-[12.5px] text-ink-2">
            Kitoblarni sanang va omborda haqiqatda nechta turganini yozing. Hisobsiz berib yuborilgan yoki yo‘qolgan kitob shu yerda
            to‘g‘rilanadi. Farq tarixda sababi bilan qoladi.
          </p>
        </div>
        <form action={kitobSanoq} className="flex flex-wrap items-end gap-2.5">
          <input type="hidden" name="id" value={q.kitob_id} />
          <input type="hidden" name="qaytish" value={bu} />
          <label className="flex w-36 flex-col gap-1">
            <span className="lbl">Omborda hozir</span>
            <input type="number" name="omborda" min={0} max={10000} required defaultValue={Math.max(q.omborda, 0)} className={`${kirishKlass} tnum`} />
          </label>
          <label className="flex min-w-60 flex-1 flex-col gap-1">
            <span className="lbl">Sabab</span>
            <input name="sabab" required minLength={3} maxLength={300} className={kirishKlass} placeholder="Masalan: 2 tasi hisobsiz berilgan" />
          </label>
          <Button type="submit">Saqlash</Button>
        </form>
        {q.band > q.omborda && (
          <p className="text-[12px] font-semibold text-warn">Diqqat: kutilayotgan buyurtmalar ({q.band} ta) ombordagidan ko‘p.</p>
        )}
      </Card>

      {/* 2. Kirim */}
      <Card className="flex flex-col gap-2 p-4">
        <h2 className="text-[15px] font-semibold">Yangi kitob keldi (kirim)</h2>
        <form action={kirimQosh} className="flex flex-wrap items-end gap-2.5">
          <input type="hidden" name="kitob" value={q.kitob_id} />
          <input type="hidden" name="qaytish" value={bu} />
          <label className="flex flex-col gap-1">
            <span className="lbl">Sana</span>
            <input type="date" name="sana" defaultValue={bugunToshkent()} className={kirishKlass} />
          </label>
          <label className="flex w-28 flex-col gap-1">
            <span className="lbl">Soni</span>
            <input type="number" name="soni" min={1} max={10000} required className={`${kirishKlass} tnum`} />
          </label>
          <label className="flex min-w-52 flex-1 flex-col gap-1">
            <span className="lbl">Izoh</span>
            <input name="izoh" maxLength={300} className={kirishKlass} placeholder="ixtiyoriy" />
          </label>
          <Button type="submit" variant="ikkilamchi">Kirim qilish</Button>
        </form>
      </Card>

      {/* 3. Kimda */}
      <section className="flex flex-col gap-2">
        <h2 className="lbl">O‘quvchilarda ({kimda.length})</h2>
        <Card className="overflow-hidden">
          {kimda.length === 0 ? (
            <div className="p-5"><Empty>Bu kitob hali hech kimga berilmagan.</Empty></div>
          ) : (
            <ul className="divide-y divide-line">
              {kimda.map(({ b, o }) => (
                <li key={`${b.id}-${o.student_id}`} className="flex min-h-11 flex-wrap items-center gap-x-3 gap-y-0.5 px-4 py-2 text-[13px]">
                  <span className="flex-1 font-semibold">{o.students?.fish ?? o.student_id}</span>
                  <span className="text-[12px] text-ink-3">{ustozGuruh(b)}</span>
                  <span className="tnum text-[12px] text-ink-3">
                    {b.berildi_vaqt ? vaqtMatni(b.berildi_vaqt) : ''} ·{' '}
                    <Link href={`${YOL}?kod=${b.kod}`} className="font-semibold text-ink-2 hover:text-brand">{b.kod}</Link>
                  </span>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </section>

      {kutilmoqda.length > 0 && (
        <section className="flex flex-col gap-2">
          <h2 className="lbl">Kutilayotgan buyurtmalar ({kutilmoqda.length})</h2>
          <Card className="overflow-hidden">
            <ul className="divide-y divide-line">
              {kutilmoqda.map((b) => {
                const n = (b.kitob_buyurtma_oquvchilar ?? []).filter((o) => o.holat === 'faol').length
                return (
                  <li key={b.id} className="flex min-h-11 flex-wrap items-center gap-3 px-4 py-2 text-[13px]">
                    <Link href={`${YOL}?kod=${b.kod}`} className="tnum font-semibold hover:text-brand">{b.kod}</Link>
                    <span className="flex-1 text-[12px] text-ink-3">{ustozGuruh(b)} · {vaqtMatni(b.created_at)}</span>
                    <span className="tnum font-semibold">{n} ta</span>
                  </li>
                )
              })}
            </ul>
          </Card>
        </section>
      )}

      {/* 4. Tarix: kirim va sanoq */}
      <section className="flex flex-col gap-2">
        <h2 className="lbl">Tarix: kirim va sanoq</h2>
        <Card className="overflow-hidden">
          {tarix.length === 0 ? (
            <div className="p-5"><Empty>Hali kirim yo‘q.</Empty></div>
          ) : (
            <ul className="divide-y divide-line">
              {tarix.map((r) =>
                r.tur === 'sanoq' ? (
                  <li key={r.t.id} className="flex min-h-11 items-center gap-3 px-4 py-2.5 text-[13px]">
                    <span className="tnum w-28 shrink-0 text-ink-3">{vaqtMatni(r.t.created_at)}</span>
                    <span className="flex min-w-0 flex-1 flex-col">
                      <span className="font-semibold">Sanoq: {r.t.oldin} → {r.t.keyin}</span>
                      <span className="text-[11.5px] text-ink-3">{[r.t.sabab, r.t.profiles?.ism].filter(Boolean).join(' · ')}</span>
                    </span>
                    <span className={`tnum font-semibold ${r.t.farq < 0 ? 'text-crit' : ''}`}>{r.t.farq > 0 ? `+${r.t.farq}` : r.t.farq}</span>
                  </li>
                ) : (
                  <li key={r.k.id} className={`flex flex-col gap-1.5 px-4 py-2.5 text-[13px] ${r.k.bekor ? 'opacity-60' : ''}`}>
                    <div className="flex min-h-11 items-center gap-3">
                      <span className="tnum w-28 shrink-0 text-ink-3">{sana(r.k.sana)}</span>
                      <span className="flex min-w-0 flex-1 flex-col">
                        <span className={`font-semibold ${r.k.bekor ? 'line-through' : ''}`}>Kirim</span>
                        <span className="text-[11.5px] text-ink-3">
                          {[r.k.profiles?.ism, r.k.izoh, r.k.tahrir_vaqt ? `tuzatilgan ${vaqtMatni(r.k.tahrir_vaqt)}` : null].filter(Boolean).join(' · ')}
                        </span>
                        {r.k.bekor && <span className="text-[11.5px] text-crit">Bekor qilingan: {r.k.bekor_sabab}</span>}
                      </span>
                      <span className={`tnum font-semibold ${r.k.bekor ? 'line-through' : ''}`}>+{r.k.soni}</span>
                    </div>
                    {!r.k.bekor && (
                      <details className="text-[12.5px]">
                        <summary className="min-h-11 cursor-pointer content-center text-ink-3">Tuzatish / bekor qilish</summary>
                        <form action={kirimTahrir} className="mt-2 flex flex-wrap items-end gap-2.5">
                          <input type="hidden" name="id" value={r.k.id} />
                          <input type="hidden" name="qaytish" value={bu} />
                          <label className="flex flex-col gap-1">
                            <span className="lbl">Sana</span>
                            <input type="date" name="sana" defaultValue={r.k.sana} className={kirishKlass} />
                          </label>
                          <label className="flex w-28 flex-col gap-1">
                            <span className="lbl">Soni</span>
                            <input type="number" name="soni" min={1} max={10000} required defaultValue={r.k.soni} className={`${kirishKlass} tnum`} />
                          </label>
                          <label className="flex min-w-52 flex-1 flex-col gap-1">
                            <span className="lbl">Izoh</span>
                            <input name="izoh" maxLength={300} defaultValue={r.k.izoh ?? ''} className={kirishKlass} />
                          </label>
                          <Button type="submit" variant="ikkilamchi">Saqlash</Button>
                        </form>
                        <form action={kirimBekor} className="mt-2 flex flex-wrap gap-2">
                          <input type="hidden" name="id" value={r.k.id} />
                          <input type="hidden" name="qaytish" value={bu} />
                          <input name="sabab" required minLength={3} maxLength={300} placeholder="Bekor qilish sababi (majburiy)" className={`${kirishKlass} max-w-sm flex-1`} />
                          <Button type="submit" variant="ogohlantirish">Kirimni bekor qilish</Button>
                        </form>
                      </details>
                    )}
                  </li>
                ),
              )}
            </ul>
          )}
        </Card>
      </section>

      {/* 5. Kitob ma'lumotlari */}
      <details className="rounded-[14px] border border-line bg-surface px-4 py-1">
        <summary className="min-h-11 cursor-pointer content-center text-[13.5px] font-semibold">Kitob ma’lumotlarini tahrirlash</summary>
        <form action={kitobTahrir} className="flex flex-wrap items-end gap-2.5 pt-1 pb-3">
          <input type="hidden" name="id" value={q.kitob_id} />
          <input type="hidden" name="qaytish" value={bu} />
          <label className="flex min-w-56 flex-1 flex-col gap-1">
            <span className="lbl">Nomi</span>
            <input name="nom" required maxLength={200} defaultValue={q.nom} className={kirishKlass} />
          </label>
          <label className="flex min-w-44 flex-col gap-1">
            <span className="lbl">Fan</span>
            <FanTanlash fanlar={fanlar} qiymat={q.subject_id} />
          </label>
          <label className="flex min-w-52 flex-1 flex-col gap-1">
            <span className="lbl">Izoh</span>
            <input name="izoh" maxLength={300} defaultValue={q.izoh ?? ''} className={kirishKlass} />
          </label>
          <Button type="submit" variant="ikkilamchi">Saqlash</Button>
        </form>
        <div className="flex flex-wrap items-center gap-2 border-t border-line py-3">
          <form action={kitobHolati}>
            <input type="hidden" name="id" value={q.kitob_id} />
            <input type="hidden" name="holat" value={q.holat === 'faol' ? 'arxiv' : 'faol'} />
            <input type="hidden" name="qaytish" value={bu} />
            <Button type="submit" variant="ikkilamchi">{q.holat === 'faol' ? 'Arxivga o‘tkazish' : 'Yana faol qilish'}</Button>
          </form>
          {harakatsiz ? (
            <form action={kitobOchir}>
              <input type="hidden" name="id" value={q.kitob_id} />
              <input type="hidden" name="qaytish" value={bu} />
              <Button type="submit" variant="ogohlantirish">Katalogdan o‘chirish</Button>
            </form>
          ) : (
            <span className="text-[12px] text-ink-3">Kirimi yoki buyurtmasi bor kitob o‘chirilmaydi — kerak bo‘lmasa arxivga o‘tkazing.</span>
          )}
        </div>
      </details>
    </>
  )
}
