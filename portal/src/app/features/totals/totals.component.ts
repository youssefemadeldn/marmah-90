import { Component, inject, signal } from '@angular/core';
import { Metrics, SuperAdminApi } from '../../core/api/super-admin.api';
import { FormatService } from '../../core/i18n/format.service';
import { TPipe } from '../../core/i18n/t.pipe';

/// The platform in numbers: clubs by status, bookings, the last thirty days, and the players who
/// have actually booked. Same endpoint as the per-club figures, read as totals.
@Component({
  selector: 'm90-totals',
  imports: [TPipe],
  template: `
    <h1>{{ 'totals' | t }}</h1>
    @if (loading()) {
      <p class="m90-hint">{{ 'loading' | t }}</p>
    } @else if (error()) {
      <p class="m90-error" role="alert">{{ 'errorGeneric' | t }}</p>
      <button class="m90-button" type="button" (click)="load()">{{ 'retry' | t }}</button>
    } @else if (metrics(); as m) {
      <section class="totals">
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.clubsActive) }}</span><span class="m90-hint">{{ 'clubsActive' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.clubsPending) }}</span><span class="m90-hint">{{ 'clubsPending' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.clubsInactive) }}</span><span class="m90-hint">{{ 'clubsInactive' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.bookingsConfirmed) }}</span><span class="m90-hint">{{ 'confirmedBookings' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.bookingsCancelled) }}</span><span class="m90-hint">{{ 'cancelledBookings' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.bookingsInLast30Days) }}</span><span class="m90-hint">{{ 'bookingsLast30' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.playersWhoBooked) }}</span><span class="m90-hint">{{ 'playersWhoBooked' | t }}</span></div>
        <div class="m90-card"><span class="totals__value">{{ format.count(m.totals.slotsAhead) }}</span><span class="m90-hint">{{ 'slotsAhead' | t }}</span></div>
      </section>
    }
  `,
  styles: [
    `
      .totals { display: grid; grid-template-columns: repeat(auto-fill, minmax(180px, 1fr)); gap: var(--m90-space-3); }
      .totals__value { display: block; font-size: 28px; font-weight: 700; }
    `,
  ],
})
export class TotalsComponent {
  private readonly api = inject(SuperAdminApi);
  readonly format = inject(FormatService);
  readonly metrics = signal<Metrics | null>(null);
  readonly loading = signal(true);
  readonly error = signal(false);

  constructor() {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(false);
    this.api.metrics().subscribe({
      next: (metrics) => {
        this.metrics.set(metrics);
        this.loading.set(false);
      },
      error: () => {
        this.error.set(true);
        this.loading.set(false);
      },
    });
  }
}
