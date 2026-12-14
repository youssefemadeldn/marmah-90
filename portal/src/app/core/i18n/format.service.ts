import { Injectable, inject } from '@angular/core';
import { LanguageService } from './language.service';

/// Dates, numbers and money in the language on screen.
///
/// A date printed as 12/14/2026 in an otherwise Arabic screen is the browser's default, not the
/// portal's: the admin reads a screen in one language and a date should not switch language under
/// them. The same goes for digits and for a currency amount, which has to read as Egyptian pounds
/// in both languages rather than as a bare number.
@Injectable({ providedIn: 'root' })
export class FormatService {
  private readonly language = inject(LanguageService);

  /// The locale the screen is in: Arabic for Arabic, British English for English (day-month-year,
  /// which is how the platform writes dates in English everywhere else).
  get locale(): string {
    return this.language.lang() === 'ar' ? 'ar-EG' : 'en-GB';
  }

  /// A date as the screen's language writes it. A missing date is an em dash, not "Invalid Date".
  date(value: string | Date | null | undefined): string {
    if (!value) return '—';
    const date = value instanceof Date ? value : new Date(value);
    if (Number.isNaN(date.getTime())) return '—';
    return new Intl.DateTimeFormat(this.locale, { dateStyle: 'medium' }).format(date);
  }

  /// A whole number with the screen's digits and grouping.
  count(value: number | null | undefined): string {
    if (value === null || value === undefined) return '—';
    return new Intl.NumberFormat(this.locale, { maximumFractionDigits: 0 }).format(value);
  }

  /// A percentage, as the commission is written.
  percent(value: number | null | undefined): string {
    if (value === null || value === undefined) return '—';
    return new Intl.NumberFormat(this.locale, { maximumFractionDigits: 2 }).format(value) + '%';
  }

  /// Money in Egyptian pounds, which is the only currency the platform takes.
  money(value: number | null | undefined): string {
    if (value === null || value === undefined) return '—';
    return new Intl.NumberFormat(this.locale, {
      style: 'currency',
      currency: 'EGP',
      maximumFractionDigits: 2,
    }).format(value);
  }
}
