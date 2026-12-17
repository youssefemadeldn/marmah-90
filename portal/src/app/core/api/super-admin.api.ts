import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, map } from 'rxjs';
import { ApiEnvelope } from '../auth/session.service';
import { environment } from '../../../environments/environment';

export interface ClubSummary {
  id: string;
  name: string;
  nameAr: string | null;
  logoUrl: string | null;
  description: string | null;
  addressLine: string | null;
  city: string | null;
  contactPhone: string | null;
  contactName: string | null;
  contactEmail: string | null;
  note: string | null;
  status: string;
  commissionRate: number | null;
  createdAt: string;
}

export interface ClubAdmin {
  id: string;
  clubId: string;
  fullName: string;
  email: string;
  phone: string | null;
  isBlocked: boolean;
}

export interface NewClubAdmin {
  clubId: string;
  fullName: string;
  email: string;
  phone?: string | null;
}

export interface PlatformTotals {
  clubsActive: number;
  clubsPending: number;
  clubsInactive: number;
  bookingsConfirmed: number;
  bookingsCancelled: number;
  bookingsInLast30Days: number;
  playersWhoBooked: number;
  slotsAhead: number;
}

export interface ClubMetrics {
  clubId: string;
  clubName: string;
  status: string;
  bookingsConfirmed: number;
  bookingsCancelled: number;
  bookingsInLast30Days: number;
  playersWhoBooked: number;
  slotsAhead: number;
  lastBookingAt: string | null;
}

export interface Metrics {
  totals: PlatformTotals;
  clubs: ClubMetrics[];
}

/// One of a club's pictures as the platform sees it. `inUse` is answered by the club's own pointer,
/// never by `status`: a picture that was replaced keeps its row and stays Active, because the row is
/// the record of what a picture replaced.
export interface ClubMedia {
  id: string;
  surface: string;
  status: string;
  inUse: boolean;
  url: string | null;
  bytes: number;
  sortOrder: number;
  removedAt: string | null;
}

/// What the portal may change about a club. Contact name and email are the applicant's, not the
/// club's, so they are shown but not edited here; the club's own phone is.
export interface UpdateClub {
  name?: string | null;
  nameAr?: string | null;
  description?: string | null;
  addressLine?: string | null;
  city?: string | null;
  contactPhone?: string | null;
  status?: string | null;
  commissionRate?: number | null;
}

/// The portal's only door to the backend: the /super-admin surface, nothing else.
@Injectable({ providedIn: 'root' })
export class SuperAdminApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${environment.apiUrl}/super-admin`;

  clubs(status?: string, city?: string): Observable<ClubSummary[]> {
    const params: Record<string, string> = {};
    if (status) params['status'] = status;
    if (city) params['city'] = city;
    return this.http
      .get<ApiEnvelope<ClubSummary[]>>(`${this.base}/clubs`, { params })
      .pipe(map((body) => body.data));
  }

  club(id: string): Observable<ClubSummary> {
    return this.http.get<ApiEnvelope<ClubSummary>>(`${this.base}/clubs/${id}`).pipe(map((b) => b.data));
  }

  requests(): Observable<ClubSummary[]> {
    return this.http.get<ApiEnvelope<ClubSummary[]>>(`${this.base}/club-requests`).pipe(map((b) => b.data));
  }

  update(id: string, patch: UpdateClub): Observable<ClubSummary> {
    return this.http
      .put<ApiEnvelope<ClubSummary>>(`${this.base}/clubs/${id}`, patch)
      .pipe(map((b) => b.data));
  }

  /// The bytes are the file; the browser's content type is only a claim, and the API checks the
  /// signature itself.
  uploadLogo(id: string, file: File): Observable<ClubSummary> {
    const form = new FormData();
    form.append('file', file);
    return this.http
      .post<ApiEnvelope<ClubSummary>>(`${this.base}/clubs/${id}/logo`, form)
      .pipe(map((b) => b.data));
  }

  /// The club's pictures: cover, gallery and logo, with what is drawn and what was taken down.
  media(clubId: string): Observable<ClubMedia[]> {
    return this.http
      .get<ApiEnvelope<ClubMedia[]>>(`${this.base}/clubs/${clubId}/media`)
      .pipe(map((b) => b.data));
  }

  /// Takes one picture down. The API clears the pointer the apps draw from, marks the row Removed and
  /// keeps the object in the bucket for the grace period, so the removal can be undone.
  takeDown(clubId: string, assetId: string): Observable<void> {
    return this.http
      .delete<ApiEnvelope<unknown>>(`${this.base}/clubs/${clubId}/media/${assetId}`)
      .pipe(map(() => undefined));
  }

  approve(id: string): Observable<ClubSummary> {
    return this.http
      .post<ApiEnvelope<ClubSummary>>(`${this.base}/club-requests/${id}/approve`, {})
      .pipe(map((b) => b.data));
  }

  /// A refusal without a reason is refused by the API too; the box here exists so the admin has to
  /// think about the words the applicant will read.
  reject(id: string, reason: string): Observable<ClubSummary> {
    return this.http
      .post<ApiEnvelope<ClubSummary>>(`${this.base}/club-requests/${id}/reject`, { reason })
      .pipe(map((b) => b.data));
  }

  admins(clubId: string): Observable<ClubAdmin[]> {
    return this.http
      .get<ApiEnvelope<ClubAdmin[]>>(`${this.base}/club-admins`, { params: { clubId } })
      .pipe(map((b) => b.data));
  }

  /// The temporary password is never in this answer: it travels by email, so no screen can read an
  /// admin's credential back out of the platform.
  createAdmin(admin: NewClubAdmin): Observable<ClubAdmin> {
    return this.http
      .post<ApiEnvelope<ClubAdmin>>(`${this.base}/club-admins`, admin)
      .pipe(map((b) => b.data));
  }

  metrics(): Observable<Metrics> {
    return this.http.get<ApiEnvelope<Metrics>>(`${this.base}/metrics`).pipe(map((b) => b.data));
  }
}
