import { test } from 'node:test'
import assert from 'node:assert/strict'
import { aloqaHolati, davomiylik, ishDaqiqa, oylikJamlanma, soatToshkent } from './xodim-davomat'
import type { XodimDavomatKun } from './types'

const kun = (o: Partial<XodimDavomatKun>): XodimDavomatKun => ({
  kod: 'WBAX001', ism: 'Diana', teacher_id: null, profile_id: null, boshqa_xodim_id: null,
  sana: '2026-12-14', keldi: '2026-12-14T03:55:00Z', ketdi: '2026-12-14T12:10:00Z', soni: 2, ...o,
})

test('soatToshkent: UTC → Toshkent (+05:00)', () => {
  assert.equal(soatToshkent('2026-12-14T03:55:00Z'), '08:55')
  assert.equal(soatToshkent(null), '—')
})

test('ishDaqiqa: bitta o‘tish — ketish noma’lum', () => {
  assert.equal(ishDaqiqa(kun({})), 495)
  assert.equal(ishDaqiqa(kun({ soni: 1 })), null)
})

test('davomiylik', () => {
  assert.equal(davomiylik(495), '8 soat 15 daq')
  assert.equal(davomiylik(45), '45 daq')
  assert.equal(davomiylik(null), '—')
})

test('aloqaHolati: 10 daqiqa chegarasi', () => {
  const hozir = new Date('2026-12-14T12:00:00Z')
  assert.equal(aloqaHolati('2026-12-14T11:55:00Z', hozir), 'yaxshi')
  assert.equal(aloqaHolati('2026-12-14T11:40:00Z', hozir), 'uzilgan')
  assert.equal(aloqaHolati(null, hozir), 'hech_qachon')
})

test('oylikJamlanma: kunlar, daqiqa, to‘liqsiz kunlar', () => {
  const r = oylikJamlanma([kun({}), kun({ sana: '2026-12-15', soni: 1 }), kun({ kod: 'WBAX002', ism: 'Abu' })])
  assert.deepEqual(r, [
    { kod: 'WBAX002', ism: 'Abu', kunlar: 1, daqiqa: 495, toliqsiz: 0 },
    { kod: 'WBAX001', ism: 'Diana', kunlar: 2, daqiqa: 495, toliqsiz: 1 },
  ])
})
