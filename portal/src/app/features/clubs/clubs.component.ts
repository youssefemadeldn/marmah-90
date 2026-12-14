import { DecimalPipe } from '@angular/common';
import { Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ClubMetrics, ClubSummary, Metrics, SuperAdminApi } from '../../core/api/super-admin.api';
import { TPipe } from '../../core/i18n/t.pipe';

/// Every club on the platform, with the figures the platform admin needs to see at a glance: who
/// it is, where, whether it is live, what it earns, and how much it is actually used. The figures
/// come from the same endpoint as the totals screen, read per club.
@Component({
  selector: 'm90-clubs',
  imports: [TPipe, DecimalPipe, RouterLink],
  template: `
    <div class="clubs__head">
      <h1>{{ 'clubs' | t }}</h1>
      <div class="clubs__filters">
        <label class="clubs__filter">
          <span class="m90-hint">{{ 'status' | t }}</span>
          <select class="m90-field" [value]="status()" (change)="onStatus($event)">
            <option value="">{{ 'allStatuses' | t }}</option>
            <option value="ACTIVE">{{ 'statusActive' | t }}</option>
            <option value="PENDING">{{ 'statusPending' | t }}</option>
            <option value="INACTIVE">{{ 'statusInactive' | t }}</option>
          </select>
        </label>
        <label class="clubs__filter">
          <span class="m90-hint">{{ 'city' | t }}</span>
          <select class="m90-field" [value]="city()" (change)="onCity($event)">
            <option value="">{{ 'allCities' | t }}</option>
            @for (option of cities(); track option) {
              <option [value]="option">{{ option }}</option>
            }
          </select>
        </label>
        @if (filtered()) {
          <button class="m90-button m90-button--ghost" type="button" (click)="clearFilters()">
            {{ 'clearFilters' | t }}
          </button>
        }
      </div>
    </div>

    @if (loading()) {
      <p class="m90-hint">{{ 'loading' | t }}</p>
    } @else if (error(); as message) {
      <p class="m90-error" role="alert">{{ message | t }}</p>
      <button class="m90-button" type="button" (click)="load()">{{ 'retry' | t }}</button>
    } @else if (rows().length === 0) {
      <p class="m90-hint">{{ (filtered() ? 'emptyFiltered' : 'emptyClubs') | t }}</p>
    } @else {
      <div class="m90-card clubs__table-wrap">
        <table class="clubs__table">
          <thead>
            <tr>
              <th scope="col">{{ 'club' | t }}</th>
              <th scope="col">{{ 'city' | t }}</th>
              <th scope="col">{{ 'status' | t }}</th>
              <th scope="col">{{ 'commission' | t }}</th>
              <th scope="col" class="clubs__num">{{ 'confirmedBookings' | t }}</th>
              <th scope="col" class="clubs__num">{{ 'bookingsLast30' | t }}</th>
              <th scope="col" class="clubs__num">{{ 'playersWhoBooked' | t }}</th>
              <th scope="col" class="clubs__num">{{ 'slotsAhead' | t }}</th>
              <th scope="col">{{ 'lastBooking' | t }}</th>
            </tr>
          </thead>
          <tbody>
            @for (row of rows(); track row.club.id) {
              <tr>
                <td>
                  <a class="clubs__name" [routerLink]="['/clubs', row.club.id]">{{ row.club.name }}</a>
                  @if (row.club.nameAr) { <span class="m90-hint">{{ row.club.nameAr }}</span> }
                </td>
                <td>{{ row.club.city || '—' }}</td>
                <td>
                  <span class="clubs__status" [attr.data-status]="row.club.status">
                    {{ statusKey(row.club.status) | t }}
                  </span>
                </td>
                <td>
                  @if (row.club.commissionRate !== null && row.club.commissionRate !== undefined) {
                    {{ row.club.commissionRate | number: '1.0-2' }}%
                  } @else {
                    —
                  }
                </td>
                <td class="clubs__num">{{ row.metrics?.bookingsConfirmed ?? 0 }}</td>
                <td class="clubs__num">{{ row.metrics?.bookingsInLast30Days ?? 0 }}</td>
                <td class="clubs__num">{{ row.metrics?.playersWhoBooked ?? 0 }}</td>
                <td class="clubs__num">{{ row.metrics?.slotsAhead ?? 0 }}</td>
                <td class="m90-hint">{{ lastBooking(row.metrics) }}</td>
              </tr>
            }
          </tbody>
        </table>
      </div>
    }
  `,
  styles: [
    `
      .clubs__head { display: flex; align-items: flex-end; justify-content: space-between; gap: var(--m90-space-4); flex-wrap: wrap; margin-bottom: var(--m90-space-4); }
      .clubs__filters { display: flex; align-items: flex-end; gap: var(--m90-space-3); flex-wrap: wrap; }
      .clubs__filter { display: grid; gap: 4px; min-width: 160px; }
      .clubs__table-wrap { padding: 0; overflow-x: auto; }
      .clubs__table { width: 100%; border-collapse: collapse; font-size: 14px; }
      .clubs__table th { text-align: start; font-weight: 600; color: var(--m90-text-hint); padding: var(--m90-space-3) var(--m90-space-4); border-bottom: 1px solid var(--m90-divider); white-space: nowrap; }
      .clubs__table td { padding: var(--m90-space-3) var(--m90-space-4); border-bottom: 1px solid var(--m90-divider); vertical-align: middle; }
      .clubs__table tbody tr:last-child td { border-bottom: 0; }
      .clubs__num { text-align: end; font-variant-numeric: tabular-nums; }
      .clubs__name { color: var(--m90-text); font-weight: 600; display: block; text-decoration: none; }
      .clubs__name:hover { color: var(--m90-primary); }
      .clubs__status { font-size: 13px; padding: 4px 10px; border-radius: 999px; background: var(--m90-primary-container); color: var(--m90-on-primary-container); white-space: nowrap; }
      .clubs__status[data-status='PENDING'] { background: #3a2f12; color: var(--m90-warning); }
      .clubs__status[data-status='INACTIVE'] { background: #1b2620; color: var(--m90-text-hint); }
    `,
  ],
})
export class ClubsComponent {
  private readonly api = inject(SuperAdminApi);

  readonly clubs = signal<ClubSummary[]>([]);
  readonly metrics = signal<ClubMetrics[]>([]);
  readonly cities = signal<string[]>([]);
  readonly status = signal('');
  readonly city = signal('');
  readonly loading = signal(true);
  readonly error = signal<string | null>(null);

  readonly filtered = computed(() => this.status() !== '' || this.city() !== '');

  /// One row per club, with the figures for that club when the metrics endpoint has them. A club
  /// with no bookings still gets a row: zero is a number worth reading, absence is not.
  readonly rows = computed(() => {
    const byClub = new Map(this.metrics().map((m) => [m.clubId, m]));
    return this.clubs().map((club) => ({ club, metrics: byClub.get(club.id) }));
  });

  constructor() {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(null);
    const status = this.status();
    const city = this.city();
    this.api.clubs(status || undefined, city || undefined).subscribe({
      next: (clubs) => {
        this.clubs.set(clubs);
        // The city options are the platform's cities, not the current answer's: a filtered list
        // must not take away the way back to another city.
        if (!this.filtered()) {
          this.cities.set(
            [...new Set(clubs.map((c) => c.city).filter((c): c is string => !!c))].sort((a, b) => a.localeCompare(b)),
          );
        }
        this.loading.set(false);
      },
      error: () => {
        this.error.set('errorGeneric');
        this.loading.set(false);
      },
    });
    this.api.metrics().subscribe({
      next: (metrics: Metrics) => this.metrics.set(metrics.clubs),
      // The list is still worth showing without the figures; the cells fall back to zero.
      error: () => this.metrics.set([]),
    });
  }

  onStatus(event: Event): void {
    this.status.set((event.target as HTMLSelectElement).value);
    this.load();
  }

  onCity(event: Event): void {
    this.city.set((event.target as HTMLSelectElement).value);
    this.load();
  }

  clearFilters(): void {
    this.status.set('');
    this.city.set('');
    this.load();
  }

  statusKey(status: string): string {
    return status === 'ACTIVE' ? 'statusActive' : status === 'PENDING' ? 'statusPending' : 'statusInactive';
  }

  lastBooking(metrics: ClubMetrics | undefined): string {
    if (!metrics?.lastBookingAt) return '—';
    return new Date(metrics.lastBookingAt).toLocaleDateString();
  }
}
