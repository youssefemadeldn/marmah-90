import { DOCUMENT } from '@angular/common';
import { Inject, Injectable, computed, signal } from '@angular/core';
import { Lang, TRANSLATIONS } from './translations';

const KEY = 'm90.portal.lang';

/// The portal's language. Arabic is the default, and switching it flips the document direction so
/// every screen is right-to-left without a second layout.
@Injectable({ providedIn: 'root' })
export class LanguageService {
  private readonly current = signal<Lang>(this.stored());

  readonly lang = this.current.asReadonly();
  readonly isRtl = computed(() => this.current() === 'ar');

  constructor(@Inject(DOCUMENT) private readonly document: Document) {
    this.apply(this.current());
  }

  toggle(): void {
    this.set(this.current() === 'ar' ? 'en' : 'ar');
  }

  set(lang: Lang): void {
    this.current.set(lang);
    localStorage.setItem(KEY, lang);
    this.apply(lang);
  }

  /// The string for a key in the current language, falling back to the key itself so a missing
  /// translation shows up as a word rather than as an empty screen.
  t(key: string): string {
    return TRANSLATIONS[this.current()][key] ?? key;
  }

  private stored(): Lang {
    const saved = localStorage.getItem(KEY);
    return saved === 'en' ? 'en' : 'ar';
  }

  private apply(lang: Lang): void {
    this.document.documentElement.lang = lang;
    this.document.body.dir = lang === 'ar' ? 'rtl' : 'ltr';
  }
}
