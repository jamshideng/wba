import type { XodimDavomatKun } from './types'

/**
 * Xodimlar davomati (0151) — Face ID terminalidan kelgan yozuvlarni ko'rsatish.
 * Hisob bazada (v_xodim_davomat_kun); bu yerda faqat ko'rinish uchun yordamchilar.
 */

/** Ko'prik dasturi har daqiqada yozadi — 10 daqiqadan eski aloqa = muammo. */
export const ALOQA_CHEGARA_DAQIQA = 10

/** ISO vaqt → Toshkent soati "09:05" */
export function soatToshkent(iso: string | null | undefined): string {
  if (!iso) return '—'
  const d = new Date(iso)
  if (Number.isNaN(d.getTime())) return '—'
  return d.toLocaleTimeString('en-GB', { timeZone: 'Asia/Tashkent', hour: '2-digit', minute: '2-digit', hour12: false })
}

/** Kelgan va ketgan orasidagi daqiqa. Bitta o'tish bo'lsa — ketish noma'lum, null. */
export function ishDaqiqa(k: Pick<XodimDavomatKun, 'keldi' | 'ketdi' | 'soni'>): number | null {
  if (k.soni < 2) return null
  const d = Math.round((new Date(k.ketdi).getTime() - new Date(k.keldi).getTime()) / 60000)
  return d > 0 ? d : null
}

/** 485 → "8 soat 05 daq" */
export function davomiylik(daqiqa: number | null): string {
  if (daqiqa == null) return '—'
  const s = Math.floor(daqiqa / 60)
  const m = daqiqa % 60
  return s ? `${s} soat ${String(m).padStart(2, '0')} daq` : `${m} daq`
}

export type AloqaHolati = 'yaxshi' | 'uzilgan' | 'hech_qachon'

export function aloqaHolati(oxirgi: string | null | undefined, hozir: Date = new Date()): AloqaHolati {
  if (!oxirgi) return 'hech_qachon'
  const farq = (hozir.getTime() - new Date(oxirgi).getTime()) / 60000
  return farq <= ALOQA_CHEGARA_DAQIQA ? 'yaxshi' : 'uzilgan'
}

export type OylikXodim = { kod: string; ism: string; kunlar: number; daqiqa: number; toliqsiz: number }

/** Oy bo'yicha: necha kun keldi, jami ish vaqti, ketishi yozilmagan kunlar. */
export function oylikJamlanma(royxat: XodimDavomatKun[]): OylikXodim[] {
  const m = new Map<string, OylikXodim>()
  for (const k of royxat) {
    const x = m.get(k.kod) ?? { kod: k.kod, ism: k.ism, kunlar: 0, daqiqa: 0, toliqsiz: 0 }
    x.kunlar += 1
    const d = ishDaqiqa(k)
    if (d == null) x.toliqsiz += 1
    else x.daqiqa += d
    m.set(k.kod, x)
  }
  return [...m.values()].sort((a, b) => a.ism.localeCompare(b.ism))
}
