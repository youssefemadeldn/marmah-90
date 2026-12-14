import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { HttpErrorResponse } from '@angular/common/http';
import { SessionService } from '../../core/auth/session.service';
import { LanguageService } from '../../core/i18n/language.service';
import { TPipe } from '../../core/i18n/t.pipe';

/// The portal's way in. One form, two languages, and a refusal that says which app the account
/// belongs to instead of failing silently.
@Component({
  selector: 'm90-login',
  imports: [FormsModule, TPipe],
  template: `
    <main class="login">
      <form class="m90-card login__card" (ngSubmit)="submit()">
        <div class="login__brand">
          <span class="login__tile">90</span>
          <div>
            <h1>{{ 'appName' | t }}</h1>
            <p class="m90-hint">{{ 'portal' | t }}</p>
          </div>
        </div>

        <label class="login__label" for="email">{{ 'email' | t }}</label>
        <input id="email" class="m90-field" type="email" name="email" [(ngModel)]="email" required autocomplete="username" />

        <label class="login__label" for="password">{{ 'password' | t }}</label>
        <input id="password" class="m90-field" type="password" name="password" [(ngModel)]="password" required autocomplete="current-password" />

        @if (error()) {
          <p class="m90-error" role="alert">{{ error() }}</p>
        }

        <button class="m90-button" type="submit" [disabled]="busy() || !email || !password">
          {{ busy() ? ('signingIn' | t) : ('signIn' | t) }}
        </button>

        <button class="m90-button m90-button--ghost" type="button" (click)="language.toggle()">
          {{ 'language' | t }}
        </button>
      </form>
    </main>
  `,
  styles: [
    `
      .login { min-height: 100vh; display: grid; place-items: center; padding: var(--m90-space-6); }
      .login__card { width: min(420px, 100%); display: grid; gap: var(--m90-space-3); }
      .login__brand { display: flex; align-items: center; gap: var(--m90-space-3); margin-bottom: var(--m90-space-3); }
      .login__tile {
        display: grid; place-items: center; width: 44px; height: 44px;
        border-radius: 10px; border: 2px solid var(--m90-primary);
        color: var(--m90-primary); font-weight: 700;
      }
      .login__label { font-size: 13px; color: var(--m90-text-secondary); }
      h1 { margin: 0; font-size: 20px; }
      p { margin: 0; }
    `,
  ],
})
export class LoginComponent {
  private readonly session = inject(SessionService);
  private readonly router = inject(Router);
  readonly language = inject(LanguageService);

  email = '';
  password = '';
  readonly busy = signal(false);
  readonly error = signal<string | null>(null);

  submit(): void {
    if (this.busy()) return;
    this.busy.set(true);
    this.error.set(null);

    this.session.signIn(this.email.trim(), this.password).subscribe({
      next: () => {
        this.busy.set(false);
        void this.router.navigate(['/clubs']);
      },
      error: (err: unknown) => {
        this.busy.set(false);
        this.error.set(this.message(err));
      },
    });
  }

  private message(err: unknown): string {
    if (err instanceof Error && err.message === 'NOT_SUPER_ADMIN') {
      return this.language.t('errorNotSuperAdmin');
    }
    if (err instanceof HttpErrorResponse && (err.status === 401 || err.status === 403)) {
      return this.language.t('errorCredentials');
    }
    return this.language.t('errorGeneric');
  }
}
