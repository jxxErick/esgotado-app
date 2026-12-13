export type EventCategory = 'SHOW' | 'FESTIVAL' | 'THEATER' | 'COMEDY' | 'SPORTS' | 'OTHER';

export const EVENT_CATEGORIES: readonly {
  readonly value: EventCategory;
  readonly label: string;
}[] = [
  { value: 'SHOW', label: 'Show' },
  { value: 'FESTIVAL', label: 'Festival' },
  { value: 'THEATER', label: 'Teatro' },
  { value: 'COMEDY', label: 'Comédia' },
  { value: 'SPORTS', label: 'Esporte' },
  { value: 'OTHER', label: 'Outros' },
];

export function categoryLabel(category: EventCategory): string {
  return EVENT_CATEGORIES.find((option) => option.value === category)?.label ?? 'Outros';
}

export function isEventCategory(value: unknown): value is EventCategory {
  return EVENT_CATEGORIES.some((option) => option.value === value);
}
