import { HttpResourceRef, httpResource } from '@angular/common/http';
import { Injectable } from '@angular/core';
import { ShowcaseQuery, ShowcaseResult } from '../models/showcase';

export const PAGE_SIZE = 12;

@Injectable({ providedIn: 'root' })
export class ShowcaseApi {
  /** Published events that match the query, asked again whenever the query changes (RF05). */
  search(query: () => ShowcaseQuery): HttpResourceRef<ShowcaseResult | undefined> {
    return httpResource<ShowcaseResult>(() => {
      const { text, category, city, page } = query();
      const params: Record<string, string | number> = { page, size: PAGE_SIZE };
      if (text) {
        params['q'] = text;
      }
      if (category) {
        params['category'] = category;
      }
      if (city) {
        params['city'] = city;
      }
      return { url: '/api/catalog/events', params };
    });
  }
}
