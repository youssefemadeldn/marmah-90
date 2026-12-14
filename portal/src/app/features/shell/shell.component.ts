import { Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { SessionService } from '../../core/auth/session.service';
import { LanguageService } from '../../core/i18n/language.service';
import { TPipe } from '../../core/i18n/t.pipe';

/// The portal's frame: the Marmah 90 mark, the three sections, the language switch and sign out.
/// Nothing club-specific lives here; the club's own identity appears on its own screen.
@Component({
  selector: 'm90-shell',
  imports: [RouterOutlet, RouterLink, RouterLinkActive, TPipe],
  template: `
    <header class="shell__bar">
      <a class="shell__brand" routerLink="/clubs">
        <span class="shell__tile">90</span>
        <span>{{ 'appName' | t }}</span>
      </a>
      <nav class="shell__nav">
        <a routerLink="/clubs" routerLinkActive="is-active">{{ 'clubs' | t }}</a>
        <a routerLink="/requests" routerLinkActive="is-active">{{ 'requests' | t }}</a>
        <a routerLink="/totals" routerLinkActive="is-active">{{ 'totals' | t }}</a>
      </nav>
      <div class="shell__actions">
        <button class="m90-button m90-button--ghost" type="button" (click)="language.toggle()">
          {{ 'language' | t }}
        </button>
        <button class="m90-button m90-button--ghost" type="button" (click)="session.signOut()">
          {{ 'signOut' | t }}
        </button>
      </div>
    </header>
    <main class="shell__body">
      <router-outlet />
    </main>
  `,
  styles: [
    `
      .shell__bar {
        display: flex; align-items: center; gap: var(--m90-space-6);
        padding: var(--m90-space-3) var(--m90-space-6);
        border-bottom: 1px solid var(--m90-divider); background: var(--m90-surface);
      }
      .shell__brand { display: flex; align-items: center; gap: var(--m90-space-2); color: var(--m90-text); text-decoration: none; font-weight: 700; }
      .shell__tile { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; border: 2px solid var(--m90-primary); color: var(--m90-primary); font-size: 13px; }
      .shell__nav { display: flex; gap: var(--m90-space-4); flex: 1; }
      .shell__nav a { color: var(--m90-text-secondary); text-decoration: none; padding: 6px 2px; }
      .shell__nav a.is-active { color: var(--m90-text); border-bottom: 2px solid var(--m90-primary); }
      .shell__actions { display: flex; gap: var(--m90-space-2); }
      .shell__body { padding: var(--m90-space-6); }
    `,
  ],
})
export class ShellComponent {
  readonly session = inject(SessionService);
  readonly language = inject(LanguageService);
  private readonly router = inject(Router);

  constructor() {
    if (!this.session.signedIn()) void this.router.navigate(['/login']);
  }
}
