import { talabProfil } from '@/lib/auth'
import { supabaseSozlanganmi } from '@/lib/supabase/env'
import { Sarlavha, Ulanmagan } from '@/components/crm'
import { Xabar } from '@/components/forma'
import { WoblarReyting } from '@/components/woblar-reyting'

export const metadata = { title: 'Woblar reytingi' }
export const dynamic = 'force-dynamic'

/** Woblar reytingi (0061/0070) — 02.12 Jamshid: o'quvchilarga qaytarildi. */
export default async function WoblarReytingi({
  searchParams,
}: {
  searchParams: Promise<{ k?: string; guruh?: string; ok?: string; xato?: string }>
}) {
  const profil = await talabProfil()
  if (!supabaseSozlanganmi()) return <Ulanmagan nom="Woblar reytingi" />
  const s = await searchParams
  return (
    <div className="flex flex-col gap-4 px-5 py-5 lg:px-7">
      <Sarlavha nom="Woblar reytingi" izoh="hozirgi woblar" />
      <Xabar ok={s.ok} xato={s.xato} />
      <WoblarReyting profil={profil} s={s} />
    </div>
  )
}
