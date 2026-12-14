import { talabRol, adminmi } from '@/lib/auth'
import { createClient } from '@/lib/supabase/server'
import { supabaseSozlanganmi } from '@/lib/supabase/env'
import { Card, CardHeader, Stat, Badge, Empty } from '@/components/ui'
import { Sarlavha, Ulanmagan } from '@/components/crm'
import { Maydon, Xabar, kirishKlass } from '@/components/forma'
import { Yuborish } from '@/components/yuborish'
import { JonliForma } from '@/components/jonli-forma'
import { SanaKiritish } from '@/components/sana-kiritish'
import { IconAlert, IconAttendance, IconStudents } from '@/components/icons'
import { bugunToshkent, davrNomi, joriyDavr, sana as sanaFormat } from '@/lib/format'
import { davrOqi, sanaOqi } from '@/lib/kiritish'
import { aloqaHolati, davomiylik, oylikJamlanma, otishTuri, soatToshkent } from '@/lib/xodim-davomat'
import type { FaceidShaxs, XodimOtish } from '@/lib/types'
import { shaxsQosh, shaxsHolat } from './actions'

export const metadata = { title: 'Xodimlar davomati' }
export const dynamic = 'force-dynamic'

function oyOxiri(davr: string): string {
  const [y, m] = davr.split('-').map(Number)
  return new Date(Date.UTC(y, m, 0)).toISOString().slice(0, 10)
}

/**
 * Xodimlar davomati (0151) — Hikvision Face ID terminalidan.
 * Yozuvlarni faqat ko'prik dasturi (scripts/faceid) qo'shadi; bu sahifa ko'rsatadi
 * va terminal raqamlarini (WBAX001) saytdagi xodimga bog'laydi.
 */
export default async function XodimDavomati({
  searchParams,
}: {
  searchParams: Promise<{ kun?: string; oy?: string; ok?: string; xato?: string }>
}) {
  const men = await talabRol('admin', 'direktor', 'qabulxona')
  if (!supabaseSozlanganmi()) return <Ulanmagan nom="Xodimlar davomati" />

  const s = await searchParams
  const bugun = bugunToshkent()
  const kun = sanaOqi(s.kun ?? null) ?? bugun
  const davr = davrOqi(s.oy ?? null) ?? kun.slice(0, 7)
  const admin = adminmi(men.rol)

  const supabase = await createClient()
  const [{ data: oyData }, { data: kunData }, { data: shaxslar }, { data: qurilmalar }] = await Promise.all([
    supabase.from('v_xodim_otishlar').select('*').gte('sana', `${davr}-01`).lte('sana', oyOxiri(davr)).limit(5000),
    supabase.from('v_xodim_otishlar').select('*').eq('sana', kun),
    supabase.from('faceid_shaxs').select('*').order('kod'),
    supabase.from('faceid_qurilma').select('qurilma, oxirgi_aloqa, holat').order('oxirgi_aloqa', { ascending: false }),
  ])

  const sList = (shaxslar ?? []) as FaceidShaxs[]
  const oy = (oyData ?? []) as XodimOtish[]
  const kunlik = new Map(((kunData ?? []) as XodimOtish[]).map((k) => [k.kod, k]))
  const faollar = sList.filter((x) => x.faol)
  // Saytda hali bog'lanmagan, lekin terminalda bor raqamlar ham ko'rinsin
  const kunQatorlar = [
    ...faollar.map((x) => ({ kod: x.kod, ism: x.ism, k: kunlik.get(x.kod) })),
    ...[...kunlik.values()].filter((k) => !faollar.some((x) => x.kod === k.kod)).map((k) => ({ kod: k.kod, ism: k.ism, k })),
  ]
  const kelganlar = kunQatorlar.filter((q) => q.k).length
  const jamlanma = oylikJamlanma(oy)

  const qurilma = (qurilmalar ?? [])[0] as { qurilma: string; oxirgi_aloqa: string; holat: { terminal?: string; yoq_xodimlar?: string[]; xato?: string } } | undefined
  const aloqa = aloqaHolati(qurilma?.oxirgi_aloqa)
  const yoqXodimlar = qurilma?.holat?.yoq_xodimlar ?? []

  let boglash: { qiymat: string; nom: string }[] = []
  if (admin) {
    const [{ data: ust }, { data: prof }, { data: bosh }] = await Promise.all([
      supabase.from('teachers').select('id, ism').eq('holat', 'faol').order('ism'),
      supabase.from('profiles').select('id, ism, rol').in('rol', ['qabulxona', 'admin', 'manager', 'direktor']).eq('holat', 'faol').order('ism'),
      supabase.from('boshqa_xodimlar').select('id, ism, lavozim').eq('holat', 'faol').order('ism'),
    ])
    boglash = [
      ...((ust ?? []) as { id: string; ism: string }[]).map((u) => ({ qiymat: `t:${u.id}`, nom: `${u.ism} — ustoz` })),
      ...((prof ?? []) as { id: string; ism: string; rol: string }[]).map((p) => ({ qiymat: `p:${p.id}`, nom: `${p.ism} — ${p.rol}` })),
      ...((bosh ?? []) as { id: number; ism: string; lavozim: string }[]).map((b) => ({ qiymat: `b:${b.id}`, nom: `${b.ism} — ${b.lavozim}` })),
    ]
  }
  const keyingiKod = `WBAX${String(sList.reduce((m, x) => Math.max(m, Number(x.kod.slice(4)) || 0), 0) + 1).padStart(3, '0')}`
  const qs = new URLSearchParams()
  if (s.kun) qs.set('kun', kun)
  if (s.oy) qs.set('oy', davr)
  const yol = `/crm/xodim-davomati${qs.size ? `?${qs}` : ''}`

  return (
    <div className="flex flex-col gap-4 px-5 py-5 lg:px-7">
      <Sarlavha nom="Xodimlar davomati" izoh="Face ID terminalidan — o‘tishlar navbat bilan kirish va chiqish deb olinadi; 1 daqiqa ichidagi takror bitta sanaladi" />
      <Xabar ok={s.ok} xato={s.xato} />

      {aloqa !== 'yaxshi' && (
        <Card className="border-brand-line px-5 py-4 text-[13.5px] leading-relaxed">
          <b>{aloqa === 'hech_qachon' ? 'Terminal hali ulanmagan.' : 'Terminal bilan aloqa uzilgan.'}</b>{' '}
          {aloqa === 'hech_qachon'
            ? 'Ko‘prik dasturi admin kompyuterida ishga tushirilgach, yozuvlar shu yerga tusha boshlaydi.'
            : `Oxirgi aloqa: ${sanaFormat(qurilma!.oxirgi_aloqa)} ${soatToshkent(qurilma!.oxirgi_aloqa)}. Admin kompyuteri yoqiqmi va dastur ishlayaptimi — tekshiring. Yozuvlar terminalda saqlanadi, aloqa tiklanganda tushadi.`}
        </Card>
      )}
      {aloqa === 'yaxshi' && qurilma?.holat?.terminal === 'javob_yoq' && (
        <Card className="border-brand-line px-5 py-4 text-[13.5px]">
          <b>Kompyuter terminalni ko‘rmayapti.</b> Terminal yoqiqmi va WBA Wi-Fi’ga ulanganmi — tekshiring.
          {qurilma.holat.xato ? <span className="text-ink-3"> ({qurilma.holat.xato})</span> : null}
        </Card>
      )}
      {yoqXodimlar.length > 0 && (
        <Card className="border-brand-line px-5 py-4 text-[13.5px]">
          <b>Terminalda yo‘q xodimlar:</b> {yoqXodimlar.join(', ')}. Ular terminaldan o‘chib ketgan — qayta kiriting.
        </Card>
      )}

      <JonliForma className="flex flex-wrap items-end gap-2.5">
        <Maydon nom="Kun">
          <SanaKiritish name="kun" defaultValue={kun} max={bugun} className={`${kirishKlass} !w-auto`} />
        </Maydon>
        <Maydon nom="Oy (jamlanma)">
          <input type="month" name="oy" defaultValue={davr} max={joriyDavr()} className={`${kirishKlass} !w-auto`} />
        </Maydon>
      </JonliForma>

      <div className="grid grid-cols-2 gap-3 lg:grid-cols-3">
        <Stat label={kun === bugun ? 'Bugun keldi' : `${sanaFormat(kun)} keldi`} value={`${kelganlar} / ${faollar.length}`} sub="xodim" ton={kelganlar ? 'ok' : 'neytral'} Icon={IconAttendance} />
        <Stat label="Terminal aloqasi" value={aloqa === 'yaxshi' ? 'Bor' : aloqa === 'uzilgan' ? 'Uzilgan' : 'Yo‘q'} sub={qurilma ? `${soatToshkent(qurilma.oxirgi_aloqa)} da` : 'hali ulanmagan'} ton={aloqa === 'yaxshi' ? 'ok' : 'brand'} Icon={IconAlert} />
        <Stat label="Terminaldagi xodimlar" value={String(faollar.length)} sub="faol raqam" Icon={IconStudents} />
      </div>

      <div className="grid grid-cols-1 gap-4 xl:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
        <Card className="flex flex-col">
          <CardHeader title={`Kun: ${sanaFormat(kun)}`} meta={`${kelganlar} ta keldi`} />
          <div className="overflow-x-auto px-3 pb-3">
            {kunQatorlar.length === 0 ? (
              <Empty>Hali xodim raqamlari qo‘shilmagan.</Empty>
            ) : (
              <table className="w-full text-[13.5px]">
                <thead className="text-left text-[12px] text-ink-3">
                  <tr>
                    <th className="px-2 py-2">Xodim</th><th className="px-2 py-2">Keldi</th><th className="px-2 py-2">Ketdi</th>
                    <th className="px-2 py-2">Umumiy</th><th className="px-2 py-2">Tanaffussiz</th><th className="px-2 py-2">O‘tishlar</th>
                  </tr>
                </thead>
                <tbody>
                  {kunQatorlar.map(({ kod, ism, k }) => (
                    <tr key={kod} className="border-t border-line align-top">
                      <td className="px-2 py-2.5"><div className="font-semibold">{ism}</div><div className="text-[11.5px] text-ink-3">{kod}</div></td>
                      <td className="px-2 py-2.5">{k ? soatToshkent(k.keldi) : <Badge ton="jim">kelmagan</Badge>}</td>
                      <td className="px-2 py-2.5">{k ? (k.soni > 1 ? soatToshkent(k.ketdi) : <span className="text-ink-3">yozilmagan</span>) : '—'}</td>
                      <td className="px-2 py-2.5">{k ? davomiylik(k.umumiy_daqiqa) : '—'}</td>
                      <td className="px-2 py-2.5">
                        {k ? davomiylik(k.ichkarida_daqiqa) : '—'}
                        {k && k.toq && k.soni > 1 ? <div className="text-[11.5px] text-ink-3">oxirgi chiqish yo‘q</div> : null}
                      </td>
                      <td className="px-2 py-2.5">
                        {k ? (
                          <details>
                            <summary className="min-h-9 cursor-pointer text-[12.5px] text-ink-2">{k.soni} marta</summary>
                            <ol className="mt-1 flex flex-col gap-0.5 text-[12.5px]">
                              {k.otishlar.map((v, i) => (
                                <li key={v}>{soatToshkent(v)} <span className="text-ink-3">— {otishTuri(i)}</span></li>
                              ))}
                            </ol>
                          </details>
                        ) : '—'}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </Card>

        <Card className="flex flex-col">
          <CardHeader title="Oy bo‘yicha" meta={davrNomi(davr)} />
          <div className="overflow-x-auto px-3 pb-3">
            {jamlanma.length === 0 ? (
              <Empty>Bu oyda yozuv yo‘q.</Empty>
            ) : (
              <table className="w-full text-[13.5px]">
                <thead className="text-left text-[12px] text-ink-3">
                  <tr><th className="px-2 py-2">Xodim</th><th className="px-2 py-2">Kun</th><th className="px-2 py-2">Umumiy</th><th className="px-2 py-2">Tanaffussiz</th></tr>
                </thead>
                <tbody>
                  {jamlanma.map((x) => (
                    <tr key={x.kod} className="border-t border-line">
                      <td className="px-2 py-2.5 font-semibold">{x.ism}</td>
                      <td className="px-2 py-2.5">{x.kunlar}{x.toliqsiz ? <span className="text-ink-3"> ({x.toliqsiz} ta chiqishsiz)</span> : null}</td>
                      <td className="px-2 py-2.5">{davomiylik(x.umumiy)}</td>
                      <td className="px-2 py-2.5">{davomiylik(x.ichkarida)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </Card>
      </div>

      {admin && (
        <Card className="flex flex-col">
          <CardHeader title="Terminal raqamlari" meta={`${sList.length} ta`} />
          <div className="flex flex-col gap-3 px-5 pb-5">
            <p className="text-[12.5px] leading-relaxed text-ink-3">
              Xodim terminalga aynan shu raqam bilan kiritiladi (Shaxs → qo‘shish → Xodim raqami). Faqat WBAX bilan
              boshlanganlar saytga tushadi — o‘quvchilar (ENWIN) bunga kirmaydi.
            </p>
            <form action={shaxsQosh} className="grid grid-cols-1 gap-3 sm:grid-cols-[130px_minmax(0,1fr)_minmax(0,1fr)_auto]">
              <input type="hidden" name="qaytish" value={yol} />
              <Maydon nom="Raqam">
                <input name="kod" required defaultValue={keyingiKod} pattern="WBAX[0-9]{3}" maxLength={7} className={kirishKlass} />
              </Maydon>
              <Maydon nom="Ism (terminaldagidek)">
                <input name="ism" required maxLength={120} placeholder="Diana Axmedova" className={kirishKlass} />
              </Maydon>
              <Maydon nom="Saytdagi xodim">
                <select name="bog" defaultValue="" className={kirishKlass}>
                  <option value="">Bog‘lanmagan</option>
                  {boglash.map((b) => <option key={b.qiymat} value={b.qiymat}>{b.nom}</option>)}
                </select>
              </Maydon>
              <div className="flex items-end"><Yuborish className="w-full">Qo‘shish</Yuborish></div>
            </form>
            {sList.length > 0 && (
              <ul className="flex flex-col divide-y divide-line rounded-[10px] border border-line">
                {sList.map((x) => (
                  <li key={x.kod} className="flex items-center justify-between gap-3 px-3 py-2">
                    <div className="text-[13.5px]">
                      <b>{x.kod}</b> · {x.ism} {x.faol ? null : <Badge ton="jim">nofaol</Badge>}
                    </div>
                    <form action={shaxsHolat}>
                      <input type="hidden" name="qaytish" value={yol} />
                      <input type="hidden" name="kod" value={x.kod} />
                      <input type="hidden" name="faol" value={x.faol ? '0' : '1'} />
                      <Yuborish tur={x.faol ? 'xavfli' : 'asosiy'}>{x.faol ? 'Nofaol qilish' : 'Faollashtirish'}</Yuborish>
                    </form>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </Card>
      )}
    </div>
  )
}
