import { Component, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ClubSummary, SuperAdminApi } from '../../core/api/super-admin.api';
import { TPipe } from '../../core/i18n/t.pipe';

/// The queue of clubs waiting for a decision: what the applicant typed, and the two answers the
/// platform can give. A refusal carries a reason, because a refusal without one is a door closed
/// with no explanation.
@Component({
  selector: 'm90-requests',
  imports: [TPipe, RouterLink],
  template: `
    <h1>{{ 'requests' | t }}</h1>

    @if (notice(); as done) {
      <p class="requests__notice" role="status">{{ done | t }}</p>
    }
    @if (decisionError()) {
      <p class="m90-error" role="alert">{{ 'errorDecision' | t }}</p>
    }

    @if (loading()) {
      <p class="m90-hint">{{ 'loading' | t }}</p>
    } @else if (error(); as message) {
      <p class="m90-error" role="alert">{{ message | t }}</p>
      <button class="m90-button" type="button" (click)="load()">{{ 'retry' | t }}</button>
    } @else if (requests().length === 0) {
      <p class="m90-hint">{{ 'emptyRequests' | t }}</p>
    } @else {
      <ul class="requests">
        @for (request of requests(); track request.id) {
          <li class="m90-card requests__row">
            <div class="requests__who">
              <h3>
                <a class="requests__name" [routerLink]="['/clubs', request.id]">{{ request.name }}</a>
                @if (request.nameAr) { <span class="m90-hint">{{ request.nameAr }}</span> }
              </h3>
              <dl>
                <dt>{{ 'city' | t }}</dt>
                <dd>{{ request.city || '—' }}</dd>
                <dt>{{ 'addressLine' | t }}</dt>
                <dd>{{ request.addressLine || '—' }}</dd>
                <dt>{{ 'contactName' | t }}</dt>
                <dd>{{ request.contactName || '—' }}</dd>
                <dt>{{ 'contactPhone' | t }}</dt>
                <dd>{{ request.contactPhone || '—' }}</dd>
                <dt>{{ 'contactEmail' | t }}</dt>
                <dd>{{ request.contactEmail || '—' }}</dd>
                <dt>{{ 'note' | t }}</dt>
                <dd>{{ request.note || '—' }}</dd>
              </dl>
            </div>

            <div class="requests__actions">
              @if (rejecting() === request.id) {
                <label class="requests__reason">
                  <span class="m90-hint">{{ 'reason' | t }}</span>
                  <textarea class="m90-field" rows="3" [value]="reason()" (input)="onReason($event)"></textarea>
                </label>
                @if (reasonMissing()) { <p class="m90-error" role="alert">{{ 'reasonRequired' | t }}</p> }
                <div class="requests__buttons">
                  <button class="m90-button" type="button" [disabled]="deciding() === request.id" (click)="confirmReject(request.id)">
                    {{ 'reject' | t }}
                  </button>
                  <button class="m90-button m90-button--ghost" type="button" (click)="cancelReject()">
                    {{ 'cancel' | t }}
                  </button>
                </div>
              } @else {
                <div class="requests__buttons">
                  <button class="m90-button" type="button" [disabled]="deciding() === request.id" (click)="approve(request.id)">
                    {{ 'approve' | t }}
                  </button>
                  <button class="m90-button m90-button--ghost" type="button" [disabled]="deciding() === request.id" (click)="openReject(request.id)">
                    {{ 'reject' | t }}
                  </button>
                </div>
              }
            </div>
          </li>
        }
      </ul>
    }
  `,
  styles: [
    `
      .requests { list-style: none; padding: 0; margin: 0; display: grid; gap: var(--m90-space-3); }
      .requests__row { display: grid; grid-template-columns: minmax(0, 1fr) minmax(220px, 320px); gap: var(--m90-space-4); align-items: start; }
      .requests__name { color: var(--m90-text); text-decoration: none; }
      .requests__name:hover { color: var(--m90-primary); }
      .requests__who dl { display: grid; grid-template-columns: max-content 1fr; gap: 6px var(--m90-space-4); margin: 0; }
      .requests__who dt { color: var(--m90-text-hint); }
      .requests__who dd { margin: 0; }
      .requests__actions { display: grid; gap: var(--m90-space-2); }
      .requests__reason { display: grid; gap: 6px; }
      .requests__reason textarea { resize: vertical; font-family: inherit; }
      .requests__buttons { display: flex; gap: var(--m90-space-2); flex-wrap: wrap; }
      .requests__notice { color: var(--m90-primary); }
      @media (max-width: 720px) { .requests__row { grid-template-columns: 1fr; } }
    `,
  ],
})
export class RequestsComponent {
  private readonly api = inject(SuperAdminApi);

  readonly requests = signal<ClubSummary[]>([]);
  readonly loading = signal(true);
  readonly error = signal<string | null>(null);
  readonly deciding = signal<string | null>(null);
  readonly rejecting = signal<string | null>(null);
  readonly reason = signal('');
  readonly reasonMissing = signal(false);
  readonly decisionError = signal(false);
  readonly notice = signal<string | null>(null);

  constructor() {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.requests().subscribe({
      next: (requests) => {
        this.requests.set(requests);
        this.loading.set(false);
      },
      error: () => {
        this.error.set('errorGeneric');
        this.loading.set(false);
      },
    });
  }

  approve(id: string): void {
    this.deciding.set(id);
    this.decisionError.set(false);
    this.api.approve(id).subscribe({
      next: () => this.done(id, 'approved'),
      error: () => this.failed(),
    });
  }

  openReject(id: string): void {
    this.rejecting.set(id);
    this.reason.set('');
    this.reasonMissing.set(false);
    this.notice.set(null);
  }

  cancelReject(): void {
    this.rejecting.set(null);
    this.reason.set('');
    this.reasonMissing.set(false);
  }

  onReason(event: Event): void {
    this.reason.set((event.target as HTMLTextAreaElement).value);
    this.reasonMissing.set(false);
  }

  confirmReject(id: string): void {
    const reason = this.reason().trim();
    if (!reason) {
      this.reasonMissing.set(true);
      return;
    }
    this.deciding.set(id);
    this.decisionError.set(false);
    this.api.reject(id, reason).subscribe({
      next: () => this.done(id, 'rejected'),
      error: () => this.failed(),
    });
  }

  /// A decided club leaves the queue at once: the list is what is still waiting, and a row that
  /// stayed would invite a second decision on a settled request.
  private done(id: string, key: 'approved' | 'rejected'): void {
    this.requests.update((requests) => requests.filter((r) => r.id !== id));
    this.deciding.set(null);
    this.rejecting.set(null);
    this.reason.set('');
    this.notice.set(key);
  }

  private failed(): void {
    this.deciding.set(null);
    this.decisionError.set(true);
  }
}
