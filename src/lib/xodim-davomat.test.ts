import { test } from 'node:test'
import assert from 'node:assert/strict'
import { aloqaHolati, davomiylik, oylikJamlanma, otishTuri, soatToshkent } from './xodim-davomat'
import type { XodimOtish } from './types'

const kun = (o: Partial<XodimOtish>): XodimOtish => ({
  kod: 'WBAX001', ism: 'Diana', teacher_id: null, profile_id: null, boshqa_xodim_id: null, sana: '2026-12-15',
  otishlar: ['2026-12-15T03:20:00Z', '2026-12-15T07:00:00Z', '2026-12-15T08:00:00Z', '2026-12-15T13:10:00Z'],
  soni: 4, keldi: '2026-12-15T03:20:00Z', ketdi: '2026-12-15T13:10:00Z', umumiy_daqiqa: 590, ichkarida_daqiqa: 530, toq: false, ...o,
})

test('soatToshkent: UTC → Toshkent (+05:00)', () => {
  assert.equal(soatToshkent('2026-12-15T03:20:00Z'), '08:20')
  assert.equal(soatToshkent(null), '—')
})

test('davomiylik', () => {
  assert.equal(davomiylik(590), '9 soat 50 daq')
  assert.equal(davomiylik(45), '45 daq')
  assert.equal(davomiylik(null), '—')
})

test('otishTuri: navbat bilan kirdi/chiqdi (0 dan sanaladi)', () => {
  assert.deepEqual([0, 1, 2, 3].map(otishTuri), ['kirdi', 'chiqdi', 'kirdi', 'chiqdi'])
})

test('aloqaHolati: 10 daqiqa chegarasi', () => {
  const hozir = new Date('2026-12-14T12:00:00Z')
  assert.equal(aloqaHolati('2026-12-14T11:55:00Z', hozir), 'yaxshi')
  assert.equal(aloqaHolati('2026-12-14T11:40:00Z', hozir), 'uzilgan')
  assert.equal(aloqaHolati(null, hozir), 'hech_qachon')
})

test('oylikJamlanma: umumiy, ichkarida, toq kunlar', () => {
  const r = oylikJamlanma([
    kun({}),
    kun({ sana: '2026-12-16', soni: 3, umumiy_daqiqa: 300, ichkarida_daqiqa: 240, toq: true }),
    kun({ kod: 'WBAX002', ism: 'Abu', soni: 1, umumiy_daqiqa: null, ichkarida_daqiqa: null, toq: true }),
  ])
  assert.deepEqual(r, [
    { kod: 'WBAX002', ism: 'Abu', kunlar: 1, umumiy: 0, ichkarida: 0, toliqsiz: 1 },
    { kod: 'WBAX001', ism: 'Diana', kunlar: 2, umumiy: 890, ichkarida: 770, toliqsiz: 1 },
  ])
})
