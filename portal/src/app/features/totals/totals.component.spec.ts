import { ComponentFixture, TestBed } from '@angular/core/testing';
import { Observable, of, throwError } from 'rxjs';
import { Metrics, SuperAdminApi } from '../../core/api/super-admin.api';
import { LanguageService } from '../../core/i18n/language.service';
import { TotalsComponent } from './totals.component';

const METRICS: Metrics = {
  totals: {
    clubsActive: 3,
    clubsPending: 2,
    clubsInactive: 1,
    bookingsConfirmed: 41,
    bookingsCancelled: 5,
    bookingsInLast30Days: 17,
    playersWhoBooked: 12,
    slotsAhead: 96,
  },
  clubs: [],
};

class FakeApi {
  reply: Metrics | 'error' = METRICS;
  calls = 0;

  metrics(): Observable<Metrics> {
    this.calls += 1;
    return this.reply === 'error' ? throwError(() => new Error('boom')) : of(this.reply);
  }
}

describe('TotalsComponent', () => {
  let fixture: ComponentFixture<TotalsComponent>;
  let api: FakeApi;

  const text = (): string => (fixture.nativeElement as HTMLElement).textContent ?? '';

  beforeEach(() => {
    localStorage.clear();
    api = new FakeApi();
    TestBed.configureTestingModule({ providers: [{ provide: SuperAdminApi, useValue: api }] });
    TestBed.inject(LanguageService).set('en');
    fixture = TestBed.createComponent(TotalsComponent);
    fixture.detectChanges();
  });

  it('shows the platform in numbers', () => {
    expect(text()).toContain('Active clubs');
    expect(text()).toContain('41');
    expect(text()).toContain('Bookings in 30 days');
    expect(text()).toContain('17');
    expect(text()).toContain('Players who booked');
    expect(text()).toContain('12');
    expect(text()).toContain('Slots ahead');
    expect(text()).toContain('96');
  });

  it('shows the error and asks again when the admin retries', () => {
    api.reply = 'error';
    (fixture.componentInstance as TotalsComponent).load();
    fixture.detectChanges();
    expect(text()).toContain('Something went wrong. Please try again.');

    api.reply = METRICS;
    const retry = (fixture.nativeElement as HTMLElement).querySelector('button') as HTMLButtonElement;
    retry.click();
    fixture.detectChanges();

    expect(api.calls).toBe(3);
    expect(text()).toContain('Active clubs');
    expect(text()).not.toContain('Something went wrong');
  });
});
