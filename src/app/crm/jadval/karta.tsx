'use client'

import Link from 'next/link'
import { useEffect, useRef, useState } from 'react'
import { jadvalXonaOzgartir } from './actions'

/** Xona varianti: shu dars vaqtida bo'shmi (band bo'lsa — kim bilan) */
export type XonaVariant = {
  id: number
  nom: string
  raqam: number
  sigim: number
  /** Shu vaqtda xonani band qilgan guruh (bo'sh bo'lsa null) */
  band: string | null
}

/**
 * Dars jadvalidagi karta (0157). Rahbariyatda bosilganda oyna ochiladi:
 * guruh ma'lumoti, jurnal va tahrir havolalari, xonani almashtirish.
 * Band xonalar tanlanmaydi; sig'imga sig'masa — ogohlantirish, lekin mumkin.
 */
export function DarsKartasi({
  children,
  className,
  style,
  sarlavha,
  title,
  guruhId,
  vaqt,
  oquvchilar,
  ustoz,
  xonaId,
  xonalar,
  qaytish,
}: {
  children: React.ReactNode
  className: string
  style: React.CSSProperties
  sarlavha: string
  title: string
  guruhId: string
  vaqt: string
  oquvchilar: number
  ustoz: string | null
  xonaId: number | null
  xonalar: XonaVariant[]
  qaytish: string
}) {
  const [ochiq, setOchiq] = useState(false)
  const [tanlov, setTanlov] = useState<string>(xonaId ? String(xonaId) : '')
  const ref = useRef<HTMLDialogElement>(null)

  useEffect(() => {
    const d = ref.current
    if (!d) return
    if (ochiq && !d.open) d.showModal()
    if (!ochiq && d.open) d.close()
  }, [ochiq])

  const tanlangan = xonalar.find((x) => String(x.id) === tanlov)
  const sigmaydi = tanlangan && oquvchilar > tanlangan.sigim

  return (
    <>
      <button
        type="button"
        title={title}
        onClick={() => {
          setTanlov(xonaId ? String(xonaId) : '')
          setOchiq(true)
        }}
        className={`${className} text-left`}
        style={style}
      >
        {children}
      </button>

      <dialog
        ref={ref}
        onClose={() => setOchiq(false)}
        onClick={(e) => e.target === e.currentTarget && setOchiq(false)}
        className="m-auto w-[min(460px,calc(100vw-24px))] rounded-[14px] border border-line bg-surface p-0 text-ink shadow-2xl backdrop:bg-black/50"
      >
        {ochiq && (
          <div className="flex flex-col gap-4 p-5">
            <div className="flex items-start justify-between gap-3">
              <div className="flex min-w-0 flex-col gap-1">
                <h2 className="font-[family-name:var(--font-display)] text-[16px] font-bold">{sarlavha}</h2>
                <p className="text-[12.5px] text-ink-3">
                  <span className="tnum font-[family-name:var(--font-mono)]">{vaqt}</span> · {oquvchilar} o‘quvchi
                  {ustoz ? ` · ${ustoz}` : ''}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setOchiq(false)}
                aria-label="Yopish"
                className="-mt-1 -mr-1 flex size-11 shrink-0 items-center justify-center rounded-lg text-[20px] text-ink-3 hover:bg-surface-2 hover:text-ink"
              >
                ×
              </button>
            </div>

            <form action={jadvalXonaOzgartir} className="flex flex-col gap-3">
              <input type="hidden" name="id" value={guruhId} />
              <input type="hidden" name="qaytish" value={qaytish} />
              <fieldset className="flex flex-col gap-1.5">
                <legend className="lbl mb-1.5">Xona</legend>
                {xonalar.map((x) => {
                  const ozi = x.id === xonaId
                  const band = !ozi && x.band
                  return (
                    <label
                      key={x.id}
                      className={`flex min-h-11 items-center gap-3 rounded-[9px] border px-3 py-2 text-[13.5px] ${
                        band
                          ? 'cursor-not-allowed border-line-soft text-ink-4'
                          : String(x.id) === tanlov
                            ? 'cursor-pointer border-brand bg-brand-soft'
                            : 'cursor-pointer border-line hover:border-ink-3'
                      }`}
                    >
                      <input
                        type="radio"
                        name="xona_id"
                        value={x.id}
                        disabled={Boolean(band)}
                        checked={String(x.id) === tanlov}
                        onChange={() => setTanlov(String(x.id))}
                        className="accent-[var(--color-brand)]"
                      />
                      <span className="flex min-w-0 flex-1 flex-col">
                        <span className="font-semibold">
                          {x.raqam}-xona · {x.nom}
                          {ozi ? <span className="font-normal text-ink-3"> · hozirgi</span> : null}
                        </span>
                        <span className="text-[11.5px] text-ink-3">
                          {x.sigim} o‘rin
                          {band ? ` · band: ${x.band}` : oquvchilar > x.sigim ? ' · sig‘maydi' : ' · bo‘sh'}
                        </span>
                      </span>
                    </label>
                  )
                })}
                <label
                  className={`flex min-h-11 cursor-pointer items-center gap-3 rounded-[9px] border px-3 py-2 text-[13.5px] ${
                    tanlov === '' ? 'border-brand bg-brand-soft' : 'border-line hover:border-ink-3'
                  }`}
                >
                  <input
                    type="radio"
                    name="xona_id"
                    value=""
                    checked={tanlov === ''}
                    onChange={() => setTanlov('')}
                    className="accent-[var(--color-brand)]"
                  />
                  <span className="text-ink-2">Xona tanlanmagan</span>
                </label>
              </fieldset>
              {sigmaydi && (
                <p className="text-[12px] text-brand">
                  Guruhda {oquvchilar} o‘quvchi, xonada {tanlangan!.sigim} o‘rin — sig‘maydi. Baribir saqlash mumkin.
                </p>
              )}
              <button
                type="submit"
                disabled={tanlov === (xonaId ? String(xonaId) : '')}
                className="flex min-h-11 items-center justify-center rounded-[10px] bg-brand px-4 text-[14px] font-semibold text-white transition hover:opacity-90 disabled:opacity-40"
              >
                Xonani saqlash
              </button>
            </form>

            <div className="flex flex-wrap gap-x-4 gap-y-1 border-t border-line-soft pt-3 text-[13px]">
              <Link href={`/crm/davomat/${guruhId}`} className="flex min-h-11 items-center font-semibold text-accent hover:text-brand">
                Davomat jurnali →
              </Link>
              <Link href={`/crm/guruhlar/${guruhId}`} className="flex min-h-11 items-center font-semibold text-accent hover:text-brand">
                Guruh sahifasi →
              </Link>
            </div>
          </div>
        )}
      </dialog>
    </>
  )
}
