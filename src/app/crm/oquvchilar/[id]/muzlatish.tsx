import { Badge } from '@/components/ui'
import { Maydon, kirishKlass } from '@/components/forma'
import { Yuborish } from '@/components/yuborish'
import { SanaKiritish } from '@/components/sana-kiritish'
import { sana, bugunToshkent } from '@/lib/format'
import { muzlatishQosh, muzlatishOzgartir } from '../actions'

export type Muzlatish = {
  id: number
  enrollment_id: string
  dan: string
  gacha: string
  sabab: string
  izoh: string | null
  bekor: boolean
  bekor_sabab: string | null
  xato: string | null
}

const SABABLAR = ['Kasallik', 'Safar', 'Ta’til', 'Oilaviy sabab', 'Boshqa']

/**
 * Muzlatish (0149) — guruh blokida: ro'yxat va yangi muzlatish formasi.
 * To'lovi bor, sababli kelmayotgan o'quvchi: muzlatilgan darslar puli
 * oyning o'sha qismi tugagach "Qayta hisob" bilan keyingi oyga o'tadi.
 */
export function MuzlatishBlok({
  studentId,
  enrollmentId,
  boshlandi,
  royxat,
  boshqaradi,
  faol,
}: {
  studentId: string
  enrollmentId: string
  boshlandi: string
  royxat: Muzlatish[]
  /** admin / direktor / manager */
  boshqaradi: boolean
  /** yozilish tugamagan */
  faol: boolean
}) {
  const bugun = bugunToshkent()
  const korinadi = royxat.filter((m) => !m.bekor)
  if (!boshqaradi && korinadi.length === 0) return null

  return (
    <div className="flex w-full flex-col gap-2">
      {korinadi.map((m) => {
        const hozir = m.dan <= bugun && bugun <= m.gacha
        const tugagan = m.gacha < bugun
        return (
          <div key={m.id} className="flex flex-col gap-1.5 rounded-[9px] border border-line-soft px-3 py-2.5 text-[12.5px]">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <span className="flex flex-wrap items-center gap-2">
                <Badge ton={hozir ? 'accent' : 'jim'}>{hozir ? 'muzlatilgan' : tugagan ? 'muzlatish tugagan' : 'muzlatish rejada'}</Badge>
                <span>
                  {sana(m.dan)} — {sana(m.gacha)} · {m.sabab}
                  {m.izoh ? ` (${m.izoh})` : ''}
                </span>
              </span>
            </div>
            {m.xato && boshqaradi && (
              <p className="text-[12px] text-brand">Qayta hisob bo‘lmadi — {m.xato}</p>
            )}
            {boshqaradi && !tugagan && (
              <details>
                <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Qaytdi / bekor qilish</summary>
                <div className="mt-2 flex flex-wrap items-end gap-3">
                  <form action={muzlatishOzgartir} className="flex flex-wrap items-end gap-2">
                    <input type="hidden" name="student_id" value={studentId} />
                    <input type="hidden" name="id" value={m.id} />
                    <input type="hidden" name="amal" value="tugat" />
                    <Maydon nom="Qaytgan kuni" className="w-44">
                      <SanaKiritish name="qaytdi" required defaultValue={bugun} className={kirishKlass} />
                    </Maydon>
                    <Yuborish kutish="…">Muddatidan oldin tugatish</Yuborish>
                  </form>
                  <form action={muzlatishOzgartir} className="flex flex-wrap items-end gap-2">
                    <input type="hidden" name="student_id" value={studentId} />
                    <input type="hidden" name="id" value={m.id} />
                    <input type="hidden" name="amal" value="bekor" />
                    <Maydon nom="Bekor sababi" className="w-52">
                      <input name="sabab" placeholder="Xato kiritilgan" className={kirishKlass} />
                    </Maydon>
                    <Yuborish kutish="…" tur="ikkilamchi">Bekor qilish</Yuborish>
                  </form>
                </div>
              </details>
            )}
          </div>
        )
      })}

      {boshqaradi && faol && (
        <details className="w-full">
          <summary className="cursor-pointer text-[12px] text-ink-3 hover:text-ink">Muzlatish</summary>
          <form action={muzlatishQosh} className="mt-2 flex flex-col gap-2">
            <input type="hidden" name="student_id" value={studentId} />
            <input type="hidden" name="enrollment_id" value={enrollmentId} />
            <div className="flex flex-wrap gap-3">
              <Maydon nom="Dan *" className="w-44">
                <SanaKiritish name="dan" required min={boshlandi} defaultValue={bugun} className={kirishKlass} />
              </Maydon>
              <Maydon nom="Gacha *" className="w-44">
                <SanaKiritish name="gacha" required min={boshlandi} className={kirishKlass} />
              </Maydon>
              <Maydon nom="Sabab *" className="w-48">
                <select name="sabab" required defaultValue="" className={kirishKlass}>
                  <option value="" disabled>Tanlang</option>
                  {SABABLAR.map((s) => (
                    <option key={s} value={s}>{s}</option>
                  ))}
                </select>
              </Maydon>
              <Maydon nom="Izoh" className="min-w-48 flex-1">
                <input name="izoh" maxLength={200} placeholder="Masalan: shifoxonada" className={kirishKlass} />
              </Maydon>
            </div>
            <p className="text-[11.5px] text-ink-3">
              Muzlatilgan kunlarda davomat o‘zi “kelmadi” bo‘ladi, ustoz belgilamaydi. Shu darslar puli oyning
              muzlatilgan qismi tugagach qayta hisoblanib, keyingi oyga o‘tadi; ustoz oyligi ham shunga mos.
            </p>
            <div>
              <Yuborish kutish="…">Muzlatish</Yuborish>
            </div>
          </form>
        </details>
      )}
    </div>
  )
}
