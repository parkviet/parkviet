import { describe, expect, it } from 'vitest'
import { buildTimezoneList, matchesTimezone } from './pos-timezone-combobox'

describe('pos-timezone-combobox helpers', () => {
  it('always includes Asia/Ho_Chi_Minh even when browser only lists Asia/Saigon', () => {
    const zones = buildTimezoneList(['Asia/Bangkok', 'Asia/Saigon'])
    expect(zones[0]).toBe('UTC')
    expect(zones).toContain('Asia/Ho_Chi_Minh')
    expect(zones).toContain('Asia/Saigon')
    expect(zones).toContain('Asia/Bangkok')
  })

  it('matches Asia/Ho_Chi_Minh by Vietnamese city names, country, IANA name, and +7 offset', () => {
    const option = { zone: 'Asia/Ho_Chi_Minh', offset: 'GMT+7' }
    expect(matchesTimezone(option, 'Ho_Chi_Minh')).toBe(true)
    expect(matchesTimezone(option, 'Hồ Chí Minh')).toBe(true)
    expect(matchesTimezone(option, 'Hà Nội')).toBe(true)
    expect(matchesTimezone(option, 'Hanoi')).toBe(true)
    expect(matchesTimezone(option, 'Việt Nam')).toBe(true)
    expect(matchesTimezone(option, 'Saigon')).toBe(true)
    expect(matchesTimezone(option, '+7')).toBe(true)
    expect(matchesTimezone(option, 'GMT+7')).toBe(true)
    expect(matchesTimezone(option, 'Tokyo')).toBe(false)
  })
})
