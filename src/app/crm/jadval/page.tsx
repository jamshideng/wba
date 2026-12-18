import Link from 'next/link'
import { talabRol, getUstoz, staffmi, ustozRejimi, adminmi } from '@/lib/auth'
import { createClient } from '@/lib/supabase/server'
import { supabaseSozlanganmi } from '@/lib/supabase/env'
import { Card, Badge, Empty } from '@/components/ui'
import { Sarlavha, Ulanmagan } from '@/components/crm'
import { vaqt, HAFTA_KUNLARI, haftaKuni, bugunToshkent, guruhQisqa } from '@/lib/format'
import { haftalikJadval, yolaklar, type JadvalGuruh } from '@/lib/jadval'
import { JadvalZoom } from './zoom'
import { DarsKartasi, type XonaVariant } from './karta'
import { Xabar } from '@/components/forma'
import { daqiqa } from '@/lib/jadval'

export const metadata = { title: 'Dars jadvali' }
export const dynamic = 'force-dynamic'

/**
 * Haftalik dars jadvali (LevelUp "Schedule" o'rni). Faol guruhlar hafta
 * kunlari bo'yicha, vaqt tartibida. Bitta ustozning darslari ustma-ust
 * tushsa — ogohlantirish. Ustozga RLS faqat o'z guruhlarini beradi.
 * Xonalar (0157): har kartada xona nomi; ?kun=N — o'sha kun xonalar bo'yicha
 * (ustunlar — xonalar), sig'imdan oshsa ogohlantirish.
 * Ko'rinish — Excel kabi setka: ustunlar hafta kunlari, qatorlar soatlar,
 * guruh kartasi o'z kuni va vaqtiga joylashadi (Jamshid, 18.10).
 */

/** Bir soat balandligi — zoom bilan o'zgaradi (CSS --soat, ./zoom.tsx) */
const soat = (n: number) => `calc(var(--soat) * ${n})`
/** Fan bo'yicha rang — bir fan har kuni bir xil rangda */
const RANGLAR = ['var(--color-osmon)', 'var(--color-binafsha)', 'var(--color-firuza)', 'var(--color-accent)', 'var(--color-ok)', 'var(--color-bronza)']

/** Toshkent vaqti bo'yicha hozirgi daqiqa (0–1439) */
function hozirToshkent(): number {
  const [s, d] = new Date()
    .toLocaleTimeString('en-GB', { timeZone: 'Asia/Tashkent', hour: '2-digit', minute: '2-digit', hour12: false })
    .split(':')
    .map(Number)
  return (s % 24) * 60 + d
}
/** Setkadagi bitta ustun: hafta ko'rinishida — kun, xonalar ko'rinishida — xona (0157) */
type Ustun = {
  kalit: string
  sarlavha: string
  izoh: string
  darslar: ReturnType<typeof haftalikJadval>[number]['darslar']
  bugun: boolean
  /** Xona sig'imi — oshsa karta ogohlantiradi */
  sigim?: number
}

export default async function DarsJadvali({
  searchParams,
}: {
  searchParams: Promise<{ kun?: string; xona?: string; ok?: string; xato?: string }>
}) {
  const sp = await searchParams
  const tanlanganKun = Number(sp.kun) || null
  const tanlanganXona = Number(sp.xona) || null
  const profil = await talabRol('admin', 'direktor', 'qabulxona', 'ustoz')
  if (!supabaseSozlanganmi()) return <Ulanmagan nom="Dars jadvali" />

  const ustoz = await getUstoz()
  const supabase = await createClient()
  const [{ data: guruhlar }, { data: yozilishlar }, { data: xonalar }] = await Promise.all([
    // Xodim "Ustoz" rolida — faqat o'z guruhlari
    ustozRejimi(profil) && ustoz
      ? supabase.from('groups').select('id, nom, kunlar, boshlanish, tugash, teacher_id, xona_id, teachers(ism)').eq('holat', 'faol').eq('teacher_id', ustoz.id)
      : supabase.from('groups').select('id, nom, kunlar, boshlanish, tugash, teacher_id, xona_id, teachers(ism)').eq('holat', 'faol'),
    supabase.from('enrollments').select('group_id').neq('holat', 'tugagan'),
    supabase.from('xonalar').select('id, raqam, nom, sigim, faol').order('raqam'),
  ])
  const xonaNomi = new Map((xonalar ?? []).map((x) => [x.id, x.nom]))
  const xonaSigimi = new Map((xonalar ?? []).map((x) => [x.id, x.sigim]))

  const soni = new Map<string, number>()
  for (const y of (yozilishlar ?? []) as { group_id: string }[]) soni.set(y.group_id, (soni.get(y.group_id) ?? 0) + 1)

  type Xom = Omit<JadvalGuruh, 'ustoz' | 'oquvchilar'> & { teachers: { ism: string } | null }
  const jadval = haftalikJadval(
    ((guruhlar ?? []) as unknown as Xom[]).map((g) => ({
      id: g.id,
      nom: g.nom,
      kunlar: g.kunlar,
      boshlanish: g.boshlanish,
      tugash: g.tugash,
      teacher_id: g.teacher_id,
      ustoz: g.teachers?.ism ?? null,
      oquvchilar: soni.get(g.id) ?? 0,
      xona_id: g.xona_id ?? null,
    })),
  )

  const bugun = haftaKuni(bugunToshkent())
  const toqnashlar = jadval.reduce((a, k) => a + k.darslar.filter((d) => d.toqnash.length).length, 0)
  const jamiDars = jadval.reduce((a, k) => a + k.darslar.length, 0)
  const xodim = staffmi(profil.rol)

  // 0157 — xonalar ko'rinishi: bitta kun, ustunlar — xonalar (+ xonasiz guruhlar)
  const xonaKuni = xodim && tanlanganKun && tanlanganKun >= 1 && tanlanganKun <= 7 ? jadval[tanlanganKun - 1] : null
  // 0157 — bitta xonaning haftasi (kun ko'rinishi tanlanmagan bo'lsa)
  const xonaFiltr = !xonaKuni && tanlanganXona && (xonalar ?? []).some((x) => x.id === tanlanganXona) ? tanlanganXona : null
  const haftalik = xonaFiltr ? jadval.map((k) => ({ ...k, darslar: k.darslar.filter((d) => d.xona_id === xonaFiltr) })) : jadval
  // Yakshanba faqat darsi bo'lsa ko'rinadi
  const kunlar = haftalik.filter((k) => k.darslar.length > 0 || k.kun <= 6)

  // 0157 — jadvaldan xona almashtirish (rahbariyat): har dars uchun xonalar bandligi
  const almashtiradi = adminmi(profil.rol) && !ustozRejimi(profil)
  const qaytish = xonaKuni ? `/crm/jadval?kun=${xonaKuni.kun}` : xonaFiltr ? `/crm/jadval?xona=${xonaFiltr}` : '/crm/jadval'
  type Barcha = { id: string; nom: string; kunlar: number[] | null; boshlanish: string | null; tugash: string | null; xona_id: number | null }
  const barcha = (guruhlar ?? []) as unknown as Barcha[]
  const xonaVariantlari = (d: Barcha): XonaVariant[] =>
    (xonalar ?? [])
      .filter((x) => x.faol || x.id === d.xona_id)
      .map((x) => {
        const [b1, t1] = [daqiqa(d.boshlanish), daqiqa(d.tugash)]
        const band = barcha.find((g) => {
          if (g.id === d.id || g.xona_id !== x.id || b1 === null) return false
          const [b2, t2] = [daqiqa(g.boshlanish), daqiqa(g.tugash)]
          return b2 !== null && (g.kunlar ?? []).some((k) => (d.kunlar ?? []).includes(k)) && b1 < (t2 ?? b2 + 90) && b2 < (t1 ?? b1 + 90)
        })
        return {
          id: x.id,
          nom: x.nom,
          raqam: x.raqam,
          sigim: x.sigim,
          band: band ? `${guruhQisqa(band.nom)} ${vaqt(band.boshlanish)}–${vaqt(band.tugash)}` : null,
        }
      })
  const ustunlar: Ustun[] = xonaKuni
    ? [
        ...(xonalar ?? [])
          .filter((x) => x.faol || xonaKuni.darslar.some((d) => d.xona_id === x.id))
          .map((x) => {
            const darslar = xonaKuni.darslar.filter((d) => d.xona_id === x.id)
            return {
              kalit: `x${x.id}`,
              sarlavha: `${x.raqam}-xona · ${x.nom}`,
              izoh: `${x.sigim} o‘rin · ${darslar.length ? `${darslar.length} ta dars` : 'bo‘sh'}`,
              darslar,
              bugun: xonaKuni.kun === bugun,
              sigim: x.sigim,
            }
          }),
        ...(xonaKuni.darslar.some((d) => !d.xona_id)
          ? [{
              kalit: 'xonasiz',
              sarlavha: 'Xona tanlanmagan',
              izoh: `${xonaKuni.darslar.filter((d) => !d.xona_id).length} ta dars`,
              darslar: xonaKuni.darslar.filter((d) => !d.xona_id),
              bugun: xonaKuni.kun === bugun,
            }]
          : []),
      ]
    : kunlar.map((k) => ({
        kalit: `k${k.kun}`,
        sarlavha: HAFTA_KUNLARI[k.kun - 1].nom,
        izoh: `${k.kun === bugun ? 'bugun · ' : ''}${k.darslar.length ? `${k.darslar.length} ta dars` : 'dars yo‘q'}`,
        darslar: k.darslar,
        bugun: k.kun === bugun,
      }))
  const xonasizSoni = jadval.reduce((a, k) => a + k.darslar.filter((d) => !d.xona_id).length, 0)
  const sigmaydi = jadval.reduce(
    (a, k) => a + k.darslar.filter((d) => d.xona_id && d.oquvchilar > (xonaSigimi.get(d.xona_id) ?? Infinity)).length,
    0,
  )

  // Setka soatlari: eng erta darsdan eng kech darsgacha (kamida 08:00–20:00)
  let boshSoat = 8
  let oxirSoat = 20
  const fanRangi = new Map<string, number>()
  for (const k of jadval)
    for (const d of yolaklar(k.darslar)) {
      boshSoat = Math.min(boshSoat, Math.floor(d.bosh / 60))
      oxirSoat = Math.max(oxirSoat, Math.ceil(d.oxir / 60))
      const fan = guruhQisqa(d.nom)
      if (!fanRangi.has(fan)) fanRangi.set(fan, fanRangi.size % RANGLAR.length)
    }
  const soatlar = Array.from({ length: oxirSoat - boshSoat }, (_, i) => boshSoat + i)
  // Kun ustuni kengligi: shu kundagi eng ko'p parallel dars soni × karta kengligi (zoom bilan o'sadi)
  const yolakSoni = ustunlar.map((u) => Math.max(1, ...yolaklar(u.darslar).map((d) => d.yolaklar)))
  const jamiYolak = yolakSoni.reduce((a, n) => a + n, 0)
  const hozir = hozirToshkent()

  return (
    <div className="flex flex-col gap-4 px-5 py-5 lg:px-7">
      <Sarlavha
        nom="Dars jadvali"
        izoh={`${xodim ? 'Barcha faol guruhlar' : `Guruhlarim${ustoz ? ` · ${ustoz.ism}` : ''}`} · haftada ${jamiDars} ta dars`}
        amal={
          toqnashlar || sigmaydi ? (
            <div className="flex flex-wrap gap-1.5">
              {toqnashlar > 0 && <Badge ton="brand">{toqnashlar} ta to‘qnashuv</Badge>}
              {sigmaydi > 0 && <Badge ton="brand">{sigmaydi} ta dars xonaga sig‘maydi</Badge>}
            </div>
          ) : undefined
        }
      />

      {xodim && (
        <nav aria-label="Ko‘rinish" className="flex flex-wrap items-center gap-1.5">
          <Link
            href="/crm/jadval"
            className={`flex min-h-11 items-center rounded-[9px] border px-3 text-[13px] font-semibold ${!xonaKuni && !xonaFiltr ? 'border-brand bg-brand-soft text-brand' : 'border-line text-ink-2 hover:text-ink'}`}
          >
            Hafta
          </Link>
          <span className="px-1 text-[12px] text-ink-3">Xonalar bo‘yicha:</span>
          {HAFTA_KUNLARI.map((k) => (
            <Link
              key={k.raqam}
              href={`/crm/jadval?kun=${k.raqam}`}
              title={`${k.nom} — xonalar bo‘yicha`}
              className={`flex min-h-11 min-w-11 items-center justify-center rounded-[9px] border px-2.5 text-[13px] font-semibold ${
                xonaKuni?.kun === k.raqam ? 'border-brand bg-brand-soft text-brand' : 'border-line text-ink-2 hover:text-ink'
              }`}
            >
              {k.qisqa}
            </Link>
          ))}
          {xonasizSoni > 0 && <span className="text-[12px] text-ink-3">· haftada {xonasizSoni} ta darsga xona tanlanmagan</span>}
        </nav>
      )}

      {xodim && (xonalar ?? []).length > 0 && (
        <nav aria-label="Xona bo‘yicha hafta" className="-mt-2 flex flex-wrap items-center gap-1.5">
          <span className="pr-1 text-[12px] text-ink-3">Bitta xonaning haftasi:</span>
          {(xonalar ?? [])
            .filter((x) => x.faol)
            .map((x) => (
              <Link
                key={x.id}
                href={xonaFiltr === x.id ? '/crm/jadval' : `/crm/jadval?xona=${x.id}`}
                className={`flex min-h-11 items-center rounded-[9px] border px-3 text-[13px] font-semibold ${
                  xonaFiltr === x.id ? 'border-brand bg-brand-soft text-brand' : 'border-line text-ink-2 hover:text-ink'
                }`}
              >
                {x.nom}
              </Link>
            ))}
          {almashtiradi && <span className="text-[12px] text-ink-3">· xonani almashtirish uchun darsni bosing</span>}
        </nav>
      )}

      <Xabar ok={sp.ok} xato={sp.xato} />

      {jamiDars === 0 ? (
        <Card className="p-5">
          <Empty>Faol guruh yo‘q.</Empty>
        </Card>
      ) : (
        <Card className="overflow-hidden">
          <JadvalZoom yolaklar={jamiYolak}>
            <div
              className="grid"
              style={{
                minWidth: 'var(--jadval-min)',
                gridTemplateColumns: `56px ${yolakSoni.map((n) => `minmax(calc(var(--karta) * ${n}), ${n}fr)`).join(' ')}`,
              }}
            >
              {/* Sarlavha qatori — kunlar */}
              <div className="sticky left-0 z-30 border-b border-line bg-surface" />
              {ustunlar.map((u) => (
                <div
                  key={u.kalit}
                  className={`flex flex-col items-center gap-0.5 border-b border-l border-line px-2 py-2.5 text-center ${
                    u.bugun && !xonaKuni ? 'bg-brand-soft' : 'bg-surface'
                  }`}
                >
                  <span className={`text-[13px] font-bold ${u.bugun && !xonaKuni ? 'text-brand' : ''}`}>{u.sarlavha}</span>
                  <span className="text-[11px] text-ink-3">{u.izoh}</span>
                </div>
              ))}

              {/* Soatlar ustuni */}
              <div className="sticky left-0 z-30 border-r border-line bg-surface" style={{ height: soat(soatlar.length) }}>
                {soatlar.map((h, i) => (
                  <span
                    key={h}
                    className="tnum absolute right-2 font-[family-name:var(--font-mono)] text-[11.5px] text-ink-3"
                    style={{ top: `calc(${soat(i)} + 4px)` }}
                  >
                    {String(h).padStart(2, '0')}:00
                  </span>
                ))}
              </div>

              {/* Kun ustunlari: soat chiziqlari (to'liq soat — qalin, yarim — ingichka) va darslar */}
              {ustunlar.map((u) => (
                <div
                  key={u.kalit}
                  className={`relative border-l border-line ${u.bugun && !xonaKuni ? 'bg-brand-soft/30' : ''}`}
                  style={{
                    height: soat(soatlar.length),
                    backgroundImage: `linear-gradient(to bottom, var(--color-line) 1px, transparent 1px), linear-gradient(to bottom, var(--color-line-soft) 1px, transparent 1px)`,
                    backgroundSize: `100% var(--soat), 100% calc(var(--soat) / 2)`,
                  }}
                >
                  {u.bugun && hozir >= boshSoat * 60 && hozir <= oxirSoat * 60 && (
                    <div
                      className="pointer-events-none absolute inset-x-0 z-20 flex items-center"
                      style={{ top: `calc(${soat((hozir - boshSoat * 60) / 60)} - 4px)` }}
                      aria-label="Hozirgi vaqt"
                    >
                      <span className="size-2 shrink-0 rounded-full bg-brand" />
                      <span className="h-0.5 flex-1 bg-brand" />
                    </div>
                  )}
                  {yolaklar(u.darslar).map((d) => {
                    const rang = RANGLAR[fanRangi.get(guruhQisqa(d.nom)) ?? 0]
                    const top = (d.bosh - boshSoat * 60) / 60
                    const davom = (d.oxir - d.bosh) / 60
                    const sigim = d.xona_id ? xonaSigimi.get(d.xona_id) : undefined
                    const ortiq = sigim !== undefined && d.oquvchilar > sigim
                    const toq = d.toqnash.length > 0 || ortiq
                    const xona = d.xona_id ? xonaNomi.get(d.xona_id) : undefined
                    const kartaTitle = `${guruhQisqa(d.nom)} · ${vaqt(d.boshlanish)}–${vaqt(d.tugash)} · ${d.oquvchilar} o‘quvchi${
                          xodim && d.ustoz ? ` · ${d.ustoz}` : ''
                        }${xona ? ` · ${xona} xonasi` : ''}${
                          d.toqnash.length ? ` · ustoz bir vaqtda: ${d.toqnash.map(guruhQisqa).join(', ')}` : ''
                        }${ortiq ? ` · xonaga sig‘maydi (${sigim} o‘rin)` : ''}`
                    const kartaKlass =
                      'absolute z-10 flex flex-col gap-0.5 overflow-hidden rounded-[8px] border-l-[3px] px-2 py-1.5 shadow-sm transition hover:z-20 hover:-translate-y-px hover:shadow-md focus-visible:z-20'
                    const kartaStil = {
                      top: `calc(${soat(top)} + 1px)`,
                      height: `calc(max(${soat(davom)}, 30px) - 2px)`,
                      left: `calc(${(d.yolak / d.yolaklar) * 100}% + 3px)`,
                      width: `calc(${100 / d.yolaklar}% - 6px)`,
                      borderLeftColor: toq ? 'var(--color-brand)' : rang,
                      background: toq ? 'var(--color-brand-soft)' : `color-mix(in srgb, ${rang} 16%, var(--color-surface))`,
                    }
                    const ichi = (
                      <>
                        {/* Joy yetsa to'liq ko'rinadi (kattalashtirilganda), sig'maganini karta kesadi */}
                        <span className="text-[12.5px] leading-tight font-bold break-words">{guruhQisqa(d.nom)}</span>
                        <span className="tnum font-[family-name:var(--font-mono)] text-[11px] text-ink-2">
                          {vaqt(d.boshlanish)}–{vaqt(d.tugash)}
                        </span>
                        <span className="text-[11px] leading-tight break-words text-ink-2">
                          {d.oquvchilar}{sigim !== undefined && xonaKuni ? `/${sigim}` : ''} o‘quvchi{xodim && d.ustoz ? ` · ${d.ustoz}` : ''}
                        </span>
                        {xona && !xonaKuni && <span className="text-[11px] leading-tight text-ink-2">{xona} xonasi</span>}
                        {d.toqnash.length > 0 && <span className="text-[11px] font-semibold text-brand">to‘qnashuv</span>}
                        {ortiq && <span className="text-[11px] font-semibold text-brand">xonaga sig‘maydi</span>}
                      </>
                    )
                    return almashtiradi ? (
                      <DarsKartasi
                        key={d.id}
                        className={kartaKlass}
                        style={kartaStil}
                        title={kartaTitle}
                        sarlavha={guruhQisqa(d.nom)}
                        guruhId={d.id}
                        vaqt={`${vaqt(d.boshlanish)}–${vaqt(d.tugash)}`}
                        oquvchilar={d.oquvchilar}
                        ustoz={d.ustoz}
                        xonaId={d.xona_id ?? null}
                        xonalar={xonaVariantlari(d as unknown as Barcha)}
                        qaytish={qaytish}
                      >
                        {ichi}
                      </DarsKartasi>
                    ) : (
                      <Link key={d.id} href={`/crm/davomat/${d.id}`} title={kartaTitle} className={kartaKlass} style={kartaStil}>
                        {ichi}
                      </Link>
                    )
                  })}
                </div>
              ))}
            </div>
          </JadvalZoom>
        </Card>
      )}
    </div>
  )
}
