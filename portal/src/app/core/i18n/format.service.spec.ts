import { TestBed } from '@angular/core/testing';
import { FormatService } from './format.service';
import { LanguageService } from './language.service';

describe('FormatService', () => {
  let format: FormatService;
  let language: LanguageService;

  beforeEach(() => {
    localStorage.clear();
    TestBed.configureTestingModule({});
    format = TestBed.inject(FormatService);
    language = TestBed.inject(LanguageService);
  });

  it('writes a date in the language on screen, not the browser default', () => {
    const value = '2026-12-14T18:00:00Z';

    language.set('en');
    const english = format.date(value);
    expect(english).toContain('2026');
    expect(english).toContain('Dec');

    language.set('ar');
    const arabic = format.date(value);
    expect(arabic).toContain('٢٠٢٦');
    // The two screens do not print the same string: an Arabic screen gets an Arabic date.
    expect(arabic).not.toBe(english);
  });

  it('writes a missing date as a dash rather than as an invalid date', () => {
    expect(format.date(null)).toBe('—');
    expect(format.date('not a date')).toBe('—');
  });

  it('writes numbers in the digits the screen uses', () => {
    language.set('en');
    expect(format.count(1234)).toBe('1,234');

    language.set('ar');
    expect(format.count(1234)).toContain('١');
  });

  it('writes money as Egyptian pounds in both languages', () => {
    language.set('en');
    expect(format.money(200)).toContain('EGP');

    language.set('ar');
    expect(format.money(200)).toMatch(/ج\.م|EGP/);
  });

  it('writes a percentage, and a dash when there is none', () => {
    language.set('en');
    expect(format.percent(12.5)).toBe('12.5%');
    expect(format.percent(null)).toBe('—');
  });
});
