import { kirishKlass } from '@/components/forma'

/* Kitoblar sahifasi va kitob sahifasi uchun umumiy bo'laklar */

export const YOL = '/crm/kitoblar'

export type Qoldiq = {
  kitob_id: string; nom: string; subject_id: string | null; holat: 'faol' | 'arxiv'; izoh: string | null
  kelgan: number; tuzatish: number; berilgan: number; qaytarilgan: number; band: number; omborda: number; bosh: number
}

export function vaqtMatni(iso: string) {
  return new Date(iso).toLocaleString('uz-UZ', { timeZone: 'Asia/Tashkent', day: '2-digit', month: '2-digit', year: '2-digit', hour: '2-digit', minute: '2-digit' })
}

export function FanTanlash({ fanlar, qiymat }: { fanlar: { id: string; nom: string }[]; qiymat?: string | null }) {
  return (
    <select name="fan" className={kirishKlass} defaultValue={qiymat ?? ''}>
      <option value="">— tanlanmagan —</option>
      {fanlar.map((f) => <option key={f.id} value={f.id}>{f.nom}</option>)}
    </select>
  )
}

/** Muqova yoki uning o'rnida nomning bosh harflari */
export function Muqova({ url, nom, klass }: { url?: string | null; nom: string; klass: string }) {
  if (url) {
    // eslint-disable-next-line @next/next/no-img-element -- Supabase storage muqovasi
    return <img src={url} alt="" loading="lazy" className={`${klass} rounded-[8px] border border-line object-cover`} />
  }
  const harf = nom.split(/\s+/).filter(Boolean).slice(0, 2).map((s) => s[0]?.toUpperCase()).join('')
  return (
    <span className={`${klass} flex items-center justify-center rounded-[8px] border border-line bg-surface-2 text-[15px] font-bold text-ink-3`}>
      {harf || '📘'}
    </span>
  )
}
