import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { Observable, of, throwError } from 'rxjs';
import { ClubSummary, SuperAdminApi } from '../../core/api/super-admin.api';
import { LanguageService } from '../../core/i18n/language.service';
import { RequestsComponent } from './requests.component';

const request = (over: Partial<ClubSummary> = {}): ClubSummary => ({
  id: 'c1',
  name: 'A New Club',
  nameAr: null,
  logoUrl: null,
  description: null,
  addressLine: '12 El Geish street',
  city: 'Tanta',
  contactPhone: '01111111111',
  contactName: 'Mona',
  contactEmail: 'mona@example.com',
  note: 'Two courts, open from six',
  status: 'PENDING',
  commissionRate: null,
  createdAt: '2026-12-10T00:00:00Z',
  ...over,
});

class FakeApi {
  requestsReply: ClubSummary[] | 'error' = [request()];
  approveCalls: string[] = [];
  rejectCalls: Array<{ id: string; reason: string }> = [];
  failDecision = false;

  requests(): Observable<ClubSummary[]> {
    return this.requestsReply === 'error' ? throwError(() => new Error('boom')) : of(this.requestsReply);
  }

  approve(id: string): Observable<ClubSummary> {
    this.approveCalls.push(id);
    return this.failDecision ? throwError(() => new Error('boom')) : of(request({ id, status: 'ACTIVE' }));
  }

  reject(id: string, reason: string): Observable<ClubSummary> {
    this.rejectCalls.push({ id, reason });
    return this.failDecision ? throwError(() => new Error('boom')) : of(request({ id, status: 'INACTIVE' }));
  }
}

describe('RequestsComponent', () => {
  let fixture: ComponentFixture<RequestsComponent>;
  let api: FakeApi;

  const text = (): string => (fixture.nativeElement as HTMLElement).textContent ?? '';
  const buttons = (): HTMLButtonElement[] =>
    Array.from((fixture.nativeElement as HTMLElement).querySelectorAll('button'));
  const button = (label: string): HTMLButtonElement =>
    buttons().find((b) => (b.textContent ?? '').trim() === label) as HTMLButtonElement;

  beforeEach(() => {
    localStorage.clear();
    api = new FakeApi();
    TestBed.configureTestingModule({
      providers: [{ provide: SuperAdminApi, useValue: api }, provideRouter([])],
    });
    TestBed.inject(LanguageService).set('en');
    fixture = TestBed.createComponent(RequestsComponent);
    fixture.detectChanges();
  });

  it('shows what the applicant wrote', () => {
    expect(text()).toContain('A New Club');
    expect(text()).toContain('Tanta');
    expect(text()).toContain('Mona');
    expect(text()).toContain('01111111111');
    expect(text()).toContain('mona@example.com');
    expect(text()).toContain('Two courts, open from six');
  });

  it('approves the club and takes it out of the queue', () => {
    button('Approve').click();
    fixture.detectChanges();

    expect(api.approveCalls).toEqual(['c1']);
    expect(text()).toContain('The club is approved and active.');
    expect(text()).toContain('No request is waiting.');
  });

  it('will not refuse without a reason, and refuses with one', () => {
    button('Reject').click();
    fixture.detectChanges();
    button('Reject').click();
    fixture.detectChanges();

    expect(text()).toContain('Write a reason first.');
    expect(api.rejectCalls.length).toBe(0);

    const box = (fixture.nativeElement as HTMLElement).querySelector('textarea') as HTMLTextAreaElement;
    box.value = 'The address is outside the city we cover';
    box.dispatchEvent(new Event('input'));
    fixture.detectChanges();
    button('Reject').click();
    fixture.detectChanges();

    expect(api.rejectCalls).toEqual([{ id: 'c1', reason: 'The address is outside the city we cover' }]);
    expect(text()).toContain('The request is refused.');
    expect(text()).toContain('No request is waiting.');
  });

  it('keeps the request and says so when the decision is refused', () => {
    api.failDecision = true;
    button('Approve').click();
    fixture.detectChanges();

    expect(text()).toContain('The decision was not saved. Please try again.');
    expect(text()).toContain('A New Club');
  });
});
