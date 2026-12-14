import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { Observable, of, throwError } from 'rxjs';
import { ClubSummary, Metrics, SuperAdminApi } from '../../core/api/super-admin.api';
import { LanguageService } from '../../core/i18n/language.service';
import { ClubsComponent } from './clubs.component';

const club = (over: Partial<ClubSummary> = {}): ClubSummary => ({
  id: 'c1',
  name: 'Kafr El Regalt Club',
  nameAr: 'نادي كفر الرجالت',
  logoUrl: null,
  description: null,
  addressLine: null,
  city: 'Kafr El Sheikh',
  contactPhone: null,
  contactName: null,
  contactEmail: null,
  note: null,
  status: 'ACTIVE',
  commissionRate: 12.5,
  createdAt: '2026-12-01T00:00:00Z',
  ...over,
});

const EMPTY_TOTALS = {
  clubsActive: 0,
  clubsPending: 0,
  clubsInactive: 0,
  bookingsConfirmed: 0,
  bookingsCancelled: 0,
  bookingsInLast30Days: 0,
  playersWhoBooked: 0,
  slotsAhead: 0,
};

/// A stand-in for the backend: the component only ever talks to SuperAdminApi, so this is the
/// whole contract it depends on.
class FakeApi {
  clubsCalls: Array<{ status?: string; city?: string }> = [];
  clubsReply: ClubSummary[] = [];
  metricsReply: Metrics = { totals: EMPTY_TOTALS, clubs: [] };
  failClubs = false;

  clubs(status?: string, city?: string): Observable<ClubSummary[]> {
    this.clubsCalls.push({ status, city });
    return this.failClubs ? throwError(() => new Error('boom')) : of(this.clubsReply);
  }

  metrics(): Observable<Metrics> {
    return of(this.metricsReply);
  }
}

describe('ClubsComponent', () => {
  let fixture: ComponentFixture<ClubsComponent>;
  let api: FakeApi;

  const text = (): string => (fixture.nativeElement as HTMLElement).textContent ?? '';
  const selects = (): HTMLSelectElement[] =>
    Array.from((fixture.nativeElement as HTMLElement).querySelectorAll('select'));

  const render = (): void => {
    fixture = TestBed.createComponent(ClubsComponent);
    fixture.detectChanges();
  };

  beforeEach(() => {
    localStorage.clear();
    api = new FakeApi();
    TestBed.configureTestingModule({
      providers: [{ provide: SuperAdminApi, useValue: api }, provideRouter([])],
    });
    TestBed.inject(LanguageService).set('en');
  });

  it('shows each club with its own figures, and zero where there are none', () => {
    api.clubsReply = [
      club(),
      club({ id: 'c2', name: 'Marmah 90', nameAr: null, city: 'Giza', status: 'INACTIVE', commissionRate: null }),
    ];
    api.metricsReply = {
      totals: EMPTY_TOTALS,
      clubs: [
        {
          clubId: 'c1',
          clubName: 'Kafr El Regalt Club',
          status: 'ACTIVE',
          bookingsConfirmed: 7,
          bookingsCancelled: 1,
          bookingsInLast30Days: 4,
          playersWhoBooked: 3,
          slotsAhead: 22,
          lastBookingAt: '2026-12-13T18:00:00Z',
        },
      ],
    };
    render();

    expect(text()).toContain('Kafr El Regalt Club');
    expect(text()).toContain('Giza');
    expect(text()).toContain('12.5%');
    expect(text()).toContain('Active');
    expect(text()).toContain('Inactive');

    const rows = (fixture.nativeElement as HTMLElement).querySelectorAll('tbody tr');
    expect(rows.length).toBe(2);
    const first = rows[0].textContent ?? '';
    expect(first).toContain('7');
    expect(first).toContain('4');
    expect(first).toContain('3');
    expect(first).toContain('22');
    // The club with no metrics still gets a row, and its figures read zero rather than blank.
    const second = rows[1].textContent ?? '';
    expect(second).toContain('Marmah 90');
    expect(second).toContain('0');
  });

  it('says so when the platform has no club at all', () => {
    api.clubsReply = [];
    render();
    expect(text()).toContain('No club yet.');
  });

  it('shows the error, and asks the API again when the admin retries', () => {
    api.failClubs = true;
    render();
    expect(text()).toContain('Something went wrong. Please try again.');

    api.failClubs = false;
    api.clubsReply = [club()];
    const retry = (fixture.nativeElement as HTMLElement).querySelector('button') as HTMLButtonElement;
    retry.click();
    fixture.detectChanges();

    expect(api.clubsCalls.length).toBe(2);
    expect(text()).toContain('Kafr El Regalt Club');
    expect(text()).not.toContain('Something went wrong');
  });

  it('sends the chosen status and city to the API', () => {
    api.clubsReply = [club(), club({ id: 'c2', name: 'Marmah 90', city: 'Giza' })];
    render();

    const [statusSelect, citySelect] = selects();
    statusSelect.value = 'ACTIVE';
    statusSelect.dispatchEvent(new Event('change'));
    fixture.detectChanges();

    expect(api.clubsCalls.at(-1)).toEqual({ status: 'ACTIVE', city: undefined });

    citySelect.value = 'Giza';
    citySelect.dispatchEvent(new Event('change'));
    fixture.detectChanges();

    expect(api.clubsCalls.at(-1)).toEqual({ status: 'ACTIVE', city: 'Giza' });
    // The city choices are the platform's, not the current answer's: filtering never strands the
    // admin in one city.
    expect(selects()[1].options.length).toBe(3);
  });

  it('separates an empty filter result from an empty platform', () => {
    api.clubsReply = [club()];
    render();
    api.clubsReply = [];
    const [statusSelect] = selects();
    statusSelect.value = 'PENDING';
    statusSelect.dispatchEvent(new Event('change'));
    fixture.detectChanges();
    expect(text()).toContain('No club matches these filters.');
  });
});
