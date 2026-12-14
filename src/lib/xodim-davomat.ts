import type { XodimOtish } from './types'

/**
 * Xodimlar davomati (0151, 0152) — Face ID terminalidan kelgan yozuvlarni ko'rsatish.
 * Hisob bazada (v_xodim_otishlar): 60 s takror tashlanadi, o'tishlar navbat bilan
 * kirish/chiqish, ichkarida = juftlar yig'indisi. Bu yerda faqat ko'rinish.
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

/** 485 → "8 soat 05 daq" */
export function davomiylik(daqiqa: number | null | undefined): string {
  if (daqiqa == null) return '—'
  const s = Math.floor(daqiqa / 60)
  const m = daqiqa % 60
  return s ? `${s} soat ${String(m).padStart(2, '0')} daq` : `${m} daq`
}

/** O'tishlar navbat bilan: 1-kirdi, 2-chiqdi, 3-kirdi … */
export function otishTuri(tartib: number): 'kirdi' | 'chiqdi' {
  return tartib % 2 === 0 ? 'kirdi' : 'chiqdi'
}

export type AloqaHolati = 'yaxshi' | 'uzilgan' | 'hech_qachon'

export function aloqaHolati(oxirgi: string | null | undefined, hozir: Date = new Date()): AloqaHolati {
  if (!oxirgi) return 'hech_qachon'
  const farq = (hozir.getTime() - new Date(oxirgi).getTime()) / 60000
  return farq <= ALOQA_CHEGARA_DAQIQA ? 'yaxshi' : 'uzilgan'
}

export type OylikXodim = { kod: string; ism: string; kunlar: number; umumiy: number; ichkarida: number; toliqsiz: number }

/** Oy bo'yicha: necha kun keldi, jami umumiy va tanaffussiz vaqt, chiqishi yozilmagan (toq) kunlar. */
export function oylikJamlanma(royxat: XodimOtish[]): OylikXodim[] {
  const m = new Map<string, OylikXodim>()
  for (const k of royxat) {
    const x = m.get(k.kod) ?? { kod: k.kod, ism: k.ism, kunlar: 0, umumiy: 0, ichkarida: 0, toliqsiz: 0 }
    x.kunlar += 1
    x.umumiy += k.umumiy_daqiqa ?? 0
    x.ichkarida += k.ichkarida_daqiqa ?? 0
    if (k.toq) x.toliqsiz += 1
    m.set(k.kod, x)
  }
  return [...m.values()].sort((a, b) => a.ism.localeCompare(b.ism))
}
