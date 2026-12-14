import { TestBed } from '@angular/core/testing';
import { LanguageService } from './language.service';

describe('LanguageService', () => {
  let service: LanguageService;

  beforeEach(() => {
    localStorage.clear();
    TestBed.configureTestingModule({});
    service = TestBed.inject(LanguageService);
  });

  it('starts in Arabic, which is the platform language', () => {
    expect(service.lang()).toBe('ar');
    expect(service.isRtl()).toBe(true);
    expect(service.t('signIn')).toBe('تسجيل الدخول');
  });

  it('switches to English, flips the direction and remembers the choice', () => {
    service.toggle();
    expect(service.lang()).toBe('en');
    expect(service.isRtl()).toBe(false);
    expect(service.t('signIn')).toBe('Sign in');
    expect(localStorage.getItem('m90.portal.lang')).toBe('en');
  });

  it('answers the key itself for a string nobody translated', () => {
    expect(service.t('a.key.that.does.not.exist')).toBe('a.key.that.does.not.exist');
  });
});
