import { NextResponse, type NextRequest } from 'next/server'
import { createAdminClient } from '@/lib/supabase/admin'
import { tg } from '@/lib/telegram'
import { saytManzil } from '@/lib/markaz'

/**
 * Face ID (0153) — har 5 daqiqa: Supabase pg_cron + pg_net chaqiradi,
 * `Authorization: Bearer <CRON_SIR>` (Vault 'cron_sir'). Kalitsiz — 401.
 *
 * 1) faceid_kechikish_yig() — bugungi kechikish takliflari (dars/ish boshlanishidan 15 daq keyin);
 * 2) faceid_xabarlar() — yuboriladigan xabarlar (aloqa uzildi/tiklandi, terminal,
 *    yo'q xodimlar, kechikishlar). Holat bazada belgilanadi — har biri bir marta;
 * 3) manager, admin, direktorga Telegram.
 *
 * Sinov: `?sinov=1` — faqat takliflar yig'iladi, xabar yuborilmaydi va belgilanmaydi.
 */
export const dynamic = 'force-dynamic'
export const maxDuration = 60

function kalitTogri(req: NextRequest) {
  const sir = process.env.CRON_SECRET || process.env.CRON_SIR
  return Boolean(sir) && req.headers.get('authorization') === `Bearer ${sir}`
}

export async function POST(req: NextRequest) {
  if (!kalitTogri(req)) return NextResponse.json({ ok: false }, { status: 401 })
  const sinov = req.nextUrl.searchParams.get('sinov') === '1'
  const db = createAdminClient()

  const { data: yigildi, error: e1 } = await db.rpc('faceid_kechikish_yig')
  if (e1) return NextResponse.json({ ok: false, bosqich: 'yig', sabab: e1.message }, { status: 500 })
  if (sinov) return NextResponse.json({ ok: true, sinov: true, yigildi })

  const { data: xabarlar, error: e2 } = await db.rpc('faceid_xabarlar')
  if (e2) return NextResponse.json({ ok: false, bosqich: 'xabarlar', sabab: e2.message }, { status: 500 })
  const royxat = (xabarlar ?? []) as string[]
  if (royxat.length === 0) return NextResponse.json({ ok: true, yigildi, xabar: 0 })

  const { data: chatlar } = await db.rpc('faceid_chatlar')
  const tugma = { inline_keyboard: [[{ text: 'Xodimlar davomati', url: `${saytManzil()}/crm/xodim-davomati` }]] }
  let yetkazildi = 0
  for (const matn of royxat) {
    for (const chat of (chatlar ?? []) as number[]) {
      const r = await tg('sendMessage', { chat_id: chat, text: matn, parse_mode: 'HTML', reply_markup: tugma })
      if (r.ok) yetkazildi++
    }
  }
  return NextResponse.json({ ok: true, yigildi, xabar: royxat.length, yetkazildi })
}

