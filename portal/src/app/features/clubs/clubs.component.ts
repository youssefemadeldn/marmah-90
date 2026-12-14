import { Component, inject, signal } from '@angular/core';
import { ClubSummary, SuperAdminApi } from '../../core/api/super-admin.api';
import { TPipe } from '../../core/i18n/t.pipe';

/// Every club, with its status. The totals per club arrive with D5's metrics; this screen is the
/// list the portal opens on.
@Component({
  selector: 'm90-clubs',
  imports: [TPipe],
  template: `
    <h1>{{ 'clubs' | t }}</h1>
    @if (loading()) {
      <p class="m90-hint">{{ 'loading' | t }}</p>
    } @else if (error()) {
      <p class="m90-error" role="alert">{{ error() }}</p>
      <button class="m90-button" type="button" (click)="load()">{{ 'retry' | t }}</button>
    } @else if (clubs().length === 0) {
      <p class="m90-hint">{{ 'emptyClubs' | t }}</p>
    } @else {
      <ul class="clubs">
        @for (club of clubs(); track club.id) {
          <li class="m90-card clubs__row">
            <div>
              <h3>{{ club.name }}</h3>
              @if (club.nameAr) { <p class="m90-hint">{{ club.nameAr }}</p> }
              @if (club.city) { <p class="m90-hint">{{ club.city }}</p> }
            </div>
            <span class="clubs__status" [attr.data-status]="club.status">{{ statusKey(club.status) | t }}</span>
          </li>
        }
      </ul>
    }
  `,
  styles: [
    `
      .clubs { list-style: none; padding: 0; margin: 0; display: grid; gap: var(--m90-space-3); }
      .clubs__row { display: flex; align-items: center; justify-content: space-between; }
      .clubs__status { font-size: 13px; padding: 4px 10px; border-radius: 999px; background: var(--m90-primary-container); color: var(--m90-on-primary-container); }
      .clubs__status[data-status='PENDING'] { background: #3a2f12; color: var(--m90-warning); }
      .clubs__status[data-status='INACTIVE'] { background: #1b2620; color: var(--m90-text-hint); }
    `,
  ],
})
export class ClubsComponent {
  private readonly api = inject(SuperAdminApi);

  readonly clubs = signal<ClubSummary[]>([]);
  readonly loading = signal(true);
  readonly error = signal<string | null>(null);

  constructor() {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.clubs().subscribe({
      next: (clubs) => {
        this.clubs.set(clubs);
        this.loading.set(false);
      },
      error: () => {
        this.error.set('errorGeneric');
        this.loading.set(false);
      },
    });
  }

  statusKey(status: string): string {
    return status === 'ACTIVE' ? 'statusActive' : status === 'PENDING' ? 'statusPending' : 'statusInactive';
  }
}
