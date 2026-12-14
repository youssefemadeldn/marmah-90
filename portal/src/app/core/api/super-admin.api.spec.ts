import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { SuperAdminApi } from './super-admin.api';
import { environment } from '../../../environments/environment';

describe('SuperAdminApi', () => {
  let api: SuperAdminApi;
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({ providers: [provideHttpClient(), provideHttpClientTesting()] });
    api = TestBed.inject(SuperAdminApi);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  it('unwraps the envelope the API answers with', () => {
    let names: string[] = [];
    api.clubs().subscribe((clubs) => (names = clubs.map((c) => c.name)));

    const request = http.expectOne((r) => r.url === `${environment.apiUrl}/super-admin/clubs`);
    expect(request.request.method).toBe('GET');
    request.flush({
      success: true,
      message: 'Success',
      errorCode: null,
      statusCode: 200,
      data: [{ id: '1', name: 'Kafr El Regalt Club', status: 'ACTIVE' }],
    });

    expect(names).toEqual(['Kafr El Regalt Club']);
  });

  it('passes the filters through as query parameters', () => {
    api.clubs('PENDING', 'Giza').subscribe();
    const request = http.expectOne((r) => r.url === `${environment.apiUrl}/super-admin/clubs`);
    expect(request.request.params.get('status')).toBe('PENDING');
    expect(request.request.params.get('city')).toBe('Giza');
    request.flush({ success: true, message: 'Success', errorCode: null, statusCode: 200, data: [] });
  });
});
