import { HttpClient } from '@angular/common/http';
import { Injectable, computed, signal } from '@angular/core';
import { Router } from '@angular/router';
import { Observable, catchError, map, of, tap, throwError } from 'rxjs';
import { environment } from '../../../environments/environment';

export interface SessionUser {
  id: string;
  fullName: string;
  email: string;
  role: string;
}

/// Holds the super admin's session. The access token lives in memory only; the refresh token is the
/// one thing that has to survive a reload, and it is what the API's own refresh endpoint expects.
@Injectable({ providedIn: 'root' })
export class SessionService {
  private static readonly RefreshKey = 'm90.portal.refresh';
  private static readonly UserKey = 'm90.portal.user';

  private readonly user = signal<SessionUser | null>(null);
  private accessToken: string | null = null;

  readonly current = this.user.asReadonly();
  readonly signedIn = computed(() => this.user() !== null);
  readonly isSuperAdmin = computed(() => this.user()?.role === 'SUPER_ADMIN');

  constructor(
    private readonly http: HttpClient,
    private readonly router: Router,
  ) {}

  token(): string | null {
    return this.accessToken;
  }

  signIn(email: string, password: string): Observable<SessionUser> {
    return this.http
      .post<ApiEnvelope<LoginPayload>>(`${environment.apiUrl}/auth/login`, { email, password })
      .pipe(
        map((body) => body.data),
        tap((payload) => {
          if (payload.user.role !== 'SUPER_ADMIN') {
            throw new NotSuperAdminError();
          }
          this.accessToken = payload.accessToken;
          localStorage.setItem(SessionService.RefreshKey, payload.refreshToken);
          // The user is not a secret and is what a reload needs to draw the shell before the
          // first API call lands. The API enforces the role on every request regardless.
          localStorage.setItem(SessionService.UserKey, JSON.stringify(payload.user));
          this.user.set(payload.user);
        }),
        map((payload) => payload.user),
      );
  }

  /// Restores a session after a reload, and is also the single refresh path the interceptor uses.
  refresh(): Observable<boolean> {
    const refreshToken = localStorage.getItem(SessionService.RefreshKey);
    if (!refreshToken) return of(false);
    return this.http
      .post<ApiEnvelope<TokenPair>>(`${environment.apiUrl}/auth/refresh`, { refreshToken })
      .pipe(
        tap((body) => {
          this.accessToken = body.data.accessToken;
          localStorage.setItem(SessionService.RefreshKey, body.data.refreshToken);
        }),
        map(() => true),
        catchError(() => {
          this.clear();
          return of(false);
        }),
      );
  }

  /// The session as the last sign-in left it, used after a successful refresh.
  restoreUser(): SessionUser | null {
    const raw = localStorage.getItem(SessionService.UserKey);
    if (!raw) return null;
    try {
      const user = JSON.parse(raw) as SessionUser;
      this.user.set(user);
      return user;
    } catch {
      return null;
    }
  }

  signOut(): void {
    this.clear();
    void this.router.navigate(['/login']);
  }

  clear(): void {
    this.accessToken = null;
    localStorage.removeItem(SessionService.RefreshKey);
    localStorage.removeItem(SessionService.UserKey);
    this.user.set(null);
  }

  mustBeSuperAdmin(): Observable<boolean> {
    if (this.isSuperAdmin()) return of(true);
    return throwError(() => new NotSuperAdminError());
  }
}

export class NotSuperAdminError extends Error {
  constructor() {
    super('NOT_SUPER_ADMIN');
  }
}

export interface ApiEnvelope<T> {
  success: boolean;
  message: string;
  errorCode: string | null;
  data: T;
  statusCode: number;
}

export interface LoginPayload {
  accessToken: string;
  refreshToken: string;
  user: SessionUser;
}

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
}
