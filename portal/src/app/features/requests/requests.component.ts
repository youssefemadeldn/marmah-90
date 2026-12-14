import { Component, inject, signal } from '@angular/core';
import { ClubSummary, SuperAdminApi } from '../../core/api/super-admin.api';
import { TPipe } from '../../core/i18n/t.pipe';

/// The approval queue: every club waiting for a decision, with what the applicant typed. Approve and
/// reject arrive in D7; this screen reads the queue.
@Component({
  selector: 'm90-requests',
  imports: [TPipe],
  template: `
    <h1>{{ 'requests' | t }}</h1>
    @if (loading()) {
      <p class="m90-hint">{{ 'loading' | t }}</p>
    } @else if (requests().length === 0) {
      <p class="m90-hint">{{ 'emptyRequests' | t }}</p>
    } @else {
      <ul class="requests">
        @for (request of requests(); track request.id) {
          <li class="m90-card">
            <h3>{{ request.name }}</h3>
            <p class="m90-hint">{{ request.city }}</p>
            <p class="m90-hint">{{ request.contactName }} · {{ request.contactEmail }}</p>
            @if (request.note) { <p>{{ request.note }}</p> }
          </li>
        }
      </ul>
    }
  `,
  styles: ['.requests { list-style: none; padding: 0; margin: 0; display: grid; gap: var(--m90-space-3); }'],
})
export class RequestsComponent {
  private readonly api = inject(SuperAdminApi);
  readonly requests = signal<ClubSummary[]>([]);
  readonly loading = signal(true);

  constructor() {
    this.api.requests().subscribe({
      next: (requests) => {
        this.requests.set(requests);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }
}
