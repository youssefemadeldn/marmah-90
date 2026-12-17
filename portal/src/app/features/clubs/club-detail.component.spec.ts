import { TestBed } from '@angular/core/testing';
import { ActivatedRoute, convertToParamMap, provideRouter } from '@angular/router';
import { Observable, of, throwError } from 'rxjs';
import { ClubAdmin, ClubMedia, ClubSummary, NewClubAdmin, SuperAdminApi, UpdateClub } from '../../core/api/super-admin.api';
import { LanguageService } from '../../core/i18n/language.service';
import { ClubDetailComponent } from './club-detail.component';

const club = (over: Partial<ClubSummary> = {}): ClubSummary => ({
  id: 'c1',
  name: 'Kafr El Regalt Club',
  nameAr: 'نادي كفر الرجالت',
  logoUrl: null,
  description: 'A club in the delta',
  addressLine: 'El Regalt street',
  city: 'Kafr El Sheikh',
  contactPhone: '01000000000',
  contactName: 'Ashraf',
  contactEmail: 'ashraf@example.com',
  note: 'We open at six',
  status: 'ACTIVE',
  commissionRate: 12.5,
  createdAt: '2026-12-01T00:00:00Z',
  ...over,
});

class FakeApi {
  clubReply: ClubSummary | 'error' = club();
  updateCalls: Array<{ id: string; patch: UpdateClub }> = [];
  updateReply: ClubSummary | 'error' = club();
  logoCalls: Array<{ id: string; name: string }> = [];
  logoReply: ClubSummary | 'error' = club({ logoUrl: '/media/clubs/c1.png' });
  adminsReply: ClubAdmin[] = [
    { id: 'a1', clubId: 'c1', fullName: 'Ashraf', email: 'ashraf@example.com', phone: '01000000000', isBlocked: false },
  ];
  createAdminCalls: NewClubAdmin[] = [];
  mediaReply: ClubMedia[] = [
    { id: 'm-cover', surface: 'ClubCover', status: 'Active', inUse: true, url: '/media/clubs/c1-cover.png', bytes: 1200, sortOrder: 0, removedAt: null },
    { id: 'm-logo-old', surface: 'ClubLogo', status: 'Active', inUse: false, url: '/media/clubs/c1-logo-old.png', bytes: 900, sortOrder: 0, removedAt: null },
  ];
  takeDownCalls: Array<{ clubId: string; assetId: string }> = [];
  takeDownReply: 'ok' | 'error' = 'ok';

  media(clubId: string): Observable<ClubMedia[]> {
    return of(this.mediaReply);
  }

  takeDown(clubId: string, assetId: string): Observable<void> {
    this.takeDownCalls.push({ clubId, assetId });
    return this.takeDownReply === 'error' ? throwError(() => new Error('boom')) : of(undefined);
  }

  createAdminReply: ClubAdmin | 'error' = {
    id: 'a2', clubId: 'c1', fullName: 'Mona', email: 'mona@example.com', phone: null, isBlocked: false,
  };

  admins(): Observable<ClubAdmin[]> {
    return of(this.adminsReply);
  }

  createAdmin(admin: NewClubAdmin): Observable<ClubAdmin> {
    this.createAdminCalls.push(admin);
    return this.createAdminReply === 'error' ? throwError(() => new Error('boom')) : of(this.createAdminReply);
  }

  club(id: string): Observable<ClubSummary> {
    return this.clubReply === 'error' ? throwError(() => new Error('boom')) : of({ ...this.clubReply, id });
  }

  update(id: string, patch: UpdateClub): Observable<ClubSummary> {
    this.updateCalls.push({ id, patch });
    return this.updateReply === 'error' ? throwError(() => new Error('boom')) : of(this.updateReply);
  }

  uploadLogo(id: string, file: File): Observable<ClubSummary> {
    this.logoCalls.push({ id, name: file.name });
    return this.logoReply === 'error' ? throwError(() => new Error('boom')) : of(this.logoReply);
  }
}

describe('ClubDetailComponent', () => {
  let api: FakeApi;
  let component: ClubDetailComponent;

  const render = (): ClubDetailComponent => {
    const fixture = TestBed.createComponent(ClubDetailComponent);
    fixture.detectChanges();
    return fixture.componentInstance;
  };

  beforeEach(() => {
    localStorage.clear();
    api = new FakeApi();
    TestBed.configureTestingModule({
      providers: [
        { provide: SuperAdminApi, useValue: api },
        provideRouter([]),
        { provide: ActivatedRoute, useValue: { snapshot: { paramMap: convertToParamMap({ id: 'c1' }) } } },
      ],
    });
    TestBed.inject(LanguageService).set('en');
    component = render();
  });

  it('fills the form from the club and shows the fallback mark when it has no logo', () => {
    expect(component.club()?.name).toBe('Kafr El Regalt Club');
    expect(component.form().city).toBe('Kafr El Sheikh');
    expect(component.form().commissionRate).toBe(12.5);
    expect(component.preview()).toBeNull();
    expect(component.dirty()).toBe(false);
  });

  it('saves what changed, and only once something has changed', () => {
    const before = api.updateCalls.length;
    component.save(new Event('submit'));
    expect(api.updateCalls.length).toBe(before);

    component.edit('name', { target: { value: 'Kafr El Regalt Club 90' } } as unknown as Event);
    expect(component.dirty()).toBe(true);

    component.save(new Event('submit'));

    expect(api.updateCalls.length).toBe(1);
    expect(api.updateCalls[0].id).toBe('c1');
    expect(api.updateCalls[0].patch.name).toBe('Kafr El Regalt Club 90');
    expect(api.updateCalls[0].patch.commissionRate).toBe(12.5);
    expect(component.saved()).toBe(true);
    expect(component.dirty()).toBe(false);
  });

  it('keeps the edit and says so when the save is refused', () => {
    api.updateReply = 'error';
    component.edit('city', { target: { value: 'Tanta' } } as unknown as Event);
    component.save(new Event('submit'));

    expect(component.saveError()).toBe(true);
    expect(component.form().city).toBe('Tanta');
    expect(component.dirty()).toBe(true);
  });

  it('takes the logo as a file and shows the one the API stored', () => {
    const file = new File([new Uint8Array([0x89, 0x50, 0x4e, 0x47])], 'logo.png', { type: 'image/png' });
    component.onLogo({ target: { files: [file], value: 'logo.png' } } as unknown as Event);

    expect(api.logoCalls).toEqual([{ id: 'c1', name: 'logo.png' }]);
    expect(component.club()?.logoUrl).toBe('/media/clubs/c1.png');
    expect(component.preview()).toBeNull();
    expect(component.logoError()).toBe(false);
  });

  it('says so when the logo is refused and leaves the club as it was', () => {
    api.logoReply = 'error';
    const file = new File([new Uint8Array([1, 2, 3])], 'logo.png', { type: 'image/png' });
    component.onLogo({ target: { files: [file], value: 'logo.png' } } as unknown as Event);

    expect(component.logoError()).toBe(true);
    expect(component.club()?.logoUrl).toBeNull();
    expect(component.preview()).toBeNull();
  });

  it('lists who administers the club', () => {
    expect(component.admins().map((a) => a.email)).toEqual(['ashraf@example.com']);
  });

  it('adds an admin and says where the temporary password went', () => {
    component.editAdmin('fullName', { target: { value: 'Mona' } } as unknown as Event);
    component.editAdmin('email', { target: { value: 'mona@example.com' } } as unknown as Event);
    component.addAdmin(new Event('submit'));

    expect(api.createAdminCalls).toEqual([
      { clubId: 'c1', fullName: 'Mona', email: 'mona@example.com', phone: null },
    ]);
    expect(component.adminCreated()).toBe('mona@example.com');
    expect(component.admins().length).toBe(2);
    // The form is cleared so the same person cannot be created twice by a second click.
    expect(component.adminForm().email).toBe('');
  });

  it('keeps the details and says so when the account is not created', () => {
    api.createAdminReply = 'error';
    component.editAdmin('fullName', { target: { value: 'Mona' } } as unknown as Event);
    component.editAdmin('email', { target: { value: 'taken@example.com' } } as unknown as Event);
    component.addAdmin(new Event('submit'));

    expect(component.adminError()).toBe(true);
    expect(component.adminForm().email).toBe('taken@example.com');
    expect(component.admins().length).toBe(1);
  });

  it('lists the club pictures and tells a drawn one from one that was replaced', () => {
    expect(component.pictures().map((p) => p.surface)).toEqual(['ClubCover', 'ClubLogo']);
    const cover = component.pictures()[0];
    const replaced = component.pictures()[1];

    // "Drawn" is the API's inUse, which reads the club's pointer. The replaced logo is still Active and
    // is still listed; it is simply not the one the club draws.
    expect(component.pictureStateKey(cover)).toBe('pictureInUse');
    expect(component.pictureStateKey(replaced)).toBe('pictureReplaced');
    expect(replaced.status).toBe('Active');
  });

  it('redraws the pictures section without the picture that was taken down', () => {
    const cover = component.pictures()[0];
    component.askRemove(cover);
    expect(component.confirming()?.id).toBe('m-cover');

    component.removePicture(cover);

    expect(api.takeDownCalls).toEqual([{ clubId: 'c1', assetId: 'm-cover' }]);
    const after = component.pictures().find((p) => p.id === 'm-cover');
    expect(after?.status).toBe('Removed');
    expect(after?.inUse).toBe(false);
    expect(component.pictureStateKey(after!)).toBe('pictureRemoved');
    expect(component.confirming()).toBeNull();
    expect(component.pictureRemoved()).toBe(true);
    // The other picture is untouched, and the head stops drawing a logo that was taken down.
    expect(component.pictures().find((p) => p.id === 'm-logo-old')?.status).toBe('Active');
  });

  it('keeps the picture and says so when the takedown is refused', () => {
    api.takeDownReply = 'error';
    const cover = component.pictures()[0];
    component.askRemove(cover);
    component.removePicture(cover);

    expect(component.pictureError()).toBe(true);
    expect(component.pictures().find((p) => p.id === 'm-cover')?.status).toBe('Active');
    expect(component.takingDown()).toBe(false);
  });

  it('asks before leaving unsaved work, and does not when there is none', () => {
    const ask = spyOn(window, 'confirm').and.returnValue(false);

    expect(component.confirmLeave()).toBe(true);
    expect(ask).not.toHaveBeenCalled();

    component.edit('name', { target: { value: 'Something else' } } as unknown as Event);
    expect(component.confirmLeave()).toBe(false);
    expect(ask).toHaveBeenCalled();
  });
});
