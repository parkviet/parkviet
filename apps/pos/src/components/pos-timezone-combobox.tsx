import {
  Combobox,
  ComboboxButtonTrigger,
  ComboboxContent,
  ComboboxEmpty,
  ComboboxItem,
  ComboboxList,
  ComboboxSearch,
  ComboboxTriggerPlaceholder,
} from '@spree/dashboard-ui'
import { useMemo } from 'react'
import { useTranslation } from 'react-i18next'

export type TimezoneOption = {
  zone: string
  offset: string
}

// Chromium / V8's `Intl.supportedValuesOf('timeZone')` returns the legacy IANA
// alias `Asia/Saigon` instead of the canonical `Asia/Ho_Chi_Minh`. Always merge
// canonical zones we rely on so `Asia/Ho_Chi_Minh` is present and selectable.
const CANONICAL_ZONES = [
  'UTC',
  'Asia/Ho_Chi_Minh',
  'Asia/Bangkok',
  'Asia/Singapore',
  'Asia/Tokyo',
  'Asia/Seoul',
  'Asia/Shanghai',
  'Asia/Hong_Kong',
  'Asia/Taipei',
  'Asia/Jakarta',
  'Asia/Kuala_Lumpur',
  'Asia/Manila',
  'Asia/Kolkata',
  'Europe/London',
  'Europe/Paris',
  'Europe/Berlin',
  'America/New_York',
  'America/Chicago',
  'America/Los_Angeles',
  'Australia/Sydney',
] as const

const ZONE_ALIASES: Record<string, readonly string[]> = {
  'Asia/Ho_Chi_Minh': [
    'ho chi minh',
    'hanoi',
    'ha noi',
    'vietnam',
    'viet nam',
    'saigon',
    'sai gon',
  ],
}

export function buildTimezoneList(browserZones?: readonly string[]): string[] {
  let detected: readonly string[] = browserZones ?? []
  if (!browserZones) {
    try {
      detected = Intl.supportedValuesOf('timeZone')
    } catch {
      detected = []
    }
  }
  const zones = new Set<string>([...CANONICAL_ZONES, ...detected])
  zones.delete('UTC')
  return ['UTC', ...[...zones].sort()]
}

const TIMEZONES = buildTimezoneList()

function utcOffset(zone: string): string {
  try {
    const parts = new Intl.DateTimeFormat('en-US', {
      timeZone: zone,
      timeZoneName: 'shortOffset',
    }).formatToParts(new Date())
    return parts.find((part) => part.type === 'timeZoneName')?.value ?? ''
  } catch {
    return ''
  }
}

function normalizeQuery(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replaceAll('đ', 'd')
    .replaceAll('_', ' ')
}

/** Matches by IANA name, GMT offset, or Vietnamese city/country aliases (e.g. "Hà Nội", "Hồ Chí Minh", "+7"). */
export function matchesTimezone(option: TimezoneOption, query: string): boolean {
  const q = normalizeQuery(query)
  if (!q) return true
  if (normalizeQuery(option.zone).includes(q)) return true
  if (option.offset.toLowerCase().includes(q)) return true
  const aliases = ZONE_ALIASES[option.zone]
  return Boolean(aliases?.some((alias) => alias.includes(q)))
}

export function PosTimezoneCombobox({
  id,
  value,
  onValueChange,
  onBlur,
  invalid,
}: {
  id?: string
  value: string | null | undefined
  onValueChange: (zone: string) => void
  onBlur?: () => void
  invalid?: boolean
}) {
  const { t } = useTranslation()
  const items = useMemo(
    () =>
      (!value || TIMEZONES.includes(value) ? TIMEZONES : [value, ...TIMEZONES]).map((zone) => ({
        zone,
        offset: utcOffset(zone),
      })),
    [value],
  )
  const selected = items.find((option) => option.zone === value) ?? null

  return (
    <Combobox
      items={items}
      value={selected}
      onValueChange={(option: TimezoneOption | null) => option && onValueChange(option.zone)}
      itemToStringLabel={(option: TimezoneOption | null) => option?.zone ?? ''}
      itemToStringValue={(option: TimezoneOption | null) => option?.zone ?? ''}
      filter={matchesTimezone}
    >
      <ComboboxButtonTrigger id={id} onBlur={onBlur} aria-invalid={invalid || undefined}>
        {selected ? (
          <span className="truncate">{selected.zone}</span>
        ) : (
          <ComboboxTriggerPlaceholder>
            {t('admin.components.timezone_combobox.placeholder')}
          </ComboboxTriggerPlaceholder>
        )}
      </ComboboxButtonTrigger>
      <ComboboxContent>
        <ComboboxSearch placeholder={t('admin.components.timezone_combobox.search_placeholder')} />
        <ComboboxEmpty>{t('admin.components.timezone_combobox.empty')}</ComboboxEmpty>
        <ComboboxList>
          {(option: TimezoneOption) => (
            <ComboboxItem key={option.zone} value={option}>
              <span className="flex min-w-0 items-center gap-3">
                <span className="truncate">{option.zone}</span>
                {option.offset && (
                  <span className="text-xs text-muted-foreground">{option.offset}</span>
                )}
              </span>
            </ComboboxItem>
          )}
        </ComboboxList>
      </ComboboxContent>
    </Combobox>
  )
}
