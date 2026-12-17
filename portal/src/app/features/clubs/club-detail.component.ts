import { Component, HostListener, computed, inject, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { ClubAdmin, ClubMedia, ClubSummary, SuperAdminApi, UpdateClub } from '../../core/api/super-admin.api';
import { LanguageService } from '../../core/i18n/language.service';
import { TPipe } from '../../core/i18n/t.pipe';

/// One club, and everything the platform admin may change about it. The logo is uploaded as bytes
/// rather than typed as a URL, so the file the API stores is the file the apps show.
interface ClubForm {
  name: string;
  nameAr: string;
  description: string;
  addressLine: string;
  city: string;
  contactPhone: string;
  status: string;
  commissionRate: number | null;
}

const toForm = (club: Partial<ClubSummary>): ClubForm => ({
  name: club.name ?? '',
  nameAr: club.nameAr ?? '',
  description: club.description ?? '',
  addressLine: club.addressLine ?? '',
  city: club.city ?? '',
  contactPhone: club.contactPhone ?? '',
  status: club.status ?? 'ACTIVE',
  commissionRate: club.commissionRate ?? null,
});

@Component({
  selector: 'm90-club-detail',
  imports: [TPipe, RouterLink],
  template: `
    <a class="m90-hint detail__back" routerLink="/clubs">← {{ 'back' | t }}</a>

    @if (loading()) {
      <p class="m90-hint">{{ 'loading' | t }}</p>
    } @else if (error(); as message) {
      <p class="m90-error" role="alert">{{ message | t }}</p>
      <button class="m90-button" type="button" (click)="load()">{{ 'retry' | t }}</button>
    } @else if (club(); as c) {
      <div class="detail__head">
        <div class="detail__mark">
          @if (preview() ?? c.logoUrl; as logo) {
            <img class="detail__logo" [src]="logo" [alt]="c.name" />
          } @else {
            <span class="detail__fallback" aria-hidden="true">90</span>
          }
        </div>
        <div>
          <h1>{{ c.name }}</h1>
          @if (c.nameAr) { <p class="m90-hint">{{ c.nameAr }}</p> }
        </div>
        <span class="detail__status" [attr.data-status]="c.status">{{ statusKey(c.status) | t }}</span>
      </div>

      <form class="m90-card detail__form" (submit)="save($event)">
        <h2>{{ 'club' | t }}</h2>
        <label class="detail__field">
          <span>{{ 'name' | t }}</span>
          <input class="m90-field" name="name" [value]="form().name" (input)="edit('name', $event)" />
        </label>
        <label class="detail__field">
          <span>{{ 'nameAr' | t }}</span>
          <input class="m90-field" name="nameAr" dir="rtl" [value]="form().nameAr" (input)="edit('nameAr', $event)" />
        </label>
        <label class="detail__field detail__field--wide">
          <span>{{ 'description' | t }}</span>
          <textarea class="m90-field" name="description" rows="3" [value]="form().description" (input)="edit('description', $event)"></textarea>
        </label>
        <label class="detail__field">
          <span>{{ 'city' | t }}</span>
          <input class="m90-field" name="city" [value]="form().city" (input)="edit('city', $event)" />
        </label>
        <label class="detail__field">
          <span>{{ 'addressLine' | t }}</span>
          <input class="m90-field" name="addressLine" [value]="form().addressLine" (input)="edit('addressLine', $event)" />
        </label>
        <label class="detail__field">
          <span>{{ 'contactPhone' | t }}</span>
          <input class="m90-field" name="contactPhone" inputmode="tel" [value]="form().contactPhone" (input)="edit('contactPhone', $event)" />
        </label>
        <label class="detail__field">
          <span>{{ 'status' | t }}</span>
          <select class="m90-field" name="status" [value]="form().status" (change)="edit('status', $event)">
            <option value="ACTIVE">{{ 'statusActive' | t }}</option>
            <option value="PENDING">{{ 'statusPending' | t }}</option>
            <option value="INACTIVE">{{ 'statusInactive' | t }}</option>
          </select>
        </label>
        <label class="detail__field">
          <span>{{ 'commission' | t }} %</span>
          <input class="m90-field" name="commissionRate" type="number" min="0" max="100" step="0.5"
                 [value]="form().commissionRate ?? ''" (input)="editCommission($event)" />
        </label>

        <div class="detail__field detail__field--wide">
          <span>{{ 'logo' | t }}</span>
          <div class="detail__logo-row">
            <label class="m90-button m90-button--ghost detail__upload">
              {{ 'uploadLogo' | t }}
              <input class="detail__file" type="file" accept="image/png,image/jpeg,image/webp" (change)="onLogo($event)" />
            </label>
            @if (uploading()) { <span class="m90-hint">{{ 'saving' | t }}</span> }
            <span class="m90-hint">{{ 'logoHint' | t }}</span>
          </div>
          @if (logoError()) { <p class="m90-error" role="alert">{{ 'errorLogo' | t }}</p> }
        </div>

        <div class="detail__actions detail__field--wide">
          @if (saveError()) { <p class="m90-error" role="alert">{{ 'errorSave' | t }}</p> }
          @if (saved()) { <p class="detail__saved" role="status">{{ 'saved' | t }}</p> }
          <button class="m90-button" type="submit" [disabled]="!dirty() || saving()">
            {{ saving() ? ('saving' | t) : ('save' | t) }}
          </button>
        </div>
      </form>

      <section class="m90-card detail__pictures">
        <h2>{{ 'pictures' | t }}</h2>
        @if (picturesLoading()) {
          <p class="m90-hint">{{ 'loading' | t }}</p>
        } @else if (pictures().length === 0) {
          <p class="m90-hint">{{ 'picturesEmpty' | t }}</p>
        } @else {
          <ul class="detail__picture-list">
            @for (picture of pictures(); track picture.id) {
              <li class="detail__picture" [attr.data-surface]="picture.surface" [attr.data-state]="pictureState(picture)">
                <span class="detail__picture-thumb">
                  @if (picture.url) { <img [src]="picture.url" [alt]="surfaceKey(picture.surface) | t" /> }
                </span>
                <span class="detail__picture-name">{{ surfaceKey(picture.surface) | t }}</span>
                <span class="detail__picture-state">{{ pictureStateKey(picture) | t }}</span>
                @if (picture.status === 'Active') {
                  <button class="m90-button m90-button--ghost detail__picture-remove" type="button" (click)="askRemove(picture)">
                    {{ 'removePicture' | t }}
                  </button>
                }
                @if (confirming()?.id === picture.id) {
                  <div class="detail__confirm" role="alertdialog" aria-live="assertive">
                    <p class="detail__confirm-name">{{ surfaceKey(picture.surface) | t }}</p>
                    <p>{{ 'removePictureBody' | t }}</p>
                    <div class="detail__actions">
                      <button class="m90-button detail__confirm-yes" type="button" [disabled]="takingDown()" (click)="removePicture(picture)">
                        {{ takingDown() ? ('saving' | t) : ('removePictureConfirm' | t) }}
                      </button>
                      <button class="m90-button m90-button--ghost" type="button" (click)="cancelRemove()">{{ 'cancel' | t }}</button>
                    </div>
                  </div>
                }
              </li>
            }
          </ul>
          @if (pictureError()) { <p class="m90-error" role="alert">{{ 'errorRemovePicture' | t }}</p> }
          @if (pictureRemoved()) { <p class="detail__saved" role="status">{{ 'pictureRemovedOk' | t }}</p> }
        }
      </section>

      <section class="m90-card detail__admins">
        <h2>{{ 'admins' | t }}</h2>
        @if (adminsLoading()) {
          <p class="m90-hint">{{ 'loading' | t }}</p>
        } @else if (admins().length === 0) {
          <p class="m90-hint">{{ 'adminsEmpty' | t }}</p>
        } @else {
          <ul class="detail__admin-list">
            @for (admin of admins(); track admin.id) {
              <li>
                <span class="detail__admin-name">{{ admin.fullName }}</span>
                <span class="m90-hint">{{ admin.email }}</span>
                @if (admin.phone) { <span class="m90-hint">{{ admin.phone }}</span> }
                @if (admin.isBlocked) { <span class="detail__status" data-status="INACTIVE">{{ 'blocked' | t }}</span> }
              </li>
            }
          </ul>
        }

        <form class="detail__admin-form" (submit)="addAdmin($event)">
          <label class="detail__field">
            <span>{{ 'adminFullName' | t }}</span>
            <input class="m90-field" name="adminFullName" [value]="adminForm().fullName" (input)="editAdmin('fullName', $event)" />
          </label>
          <label class="detail__field">
            <span>{{ 'email' | t }}</span>
            <input class="m90-field" name="adminEmail" type="email" inputmode="email" [value]="adminForm().email" (input)="editAdmin('email', $event)" />
          </label>
          <label class="detail__field">
            <span>{{ 'adminPhone' | t }} ({{ 'optional' | t }})</span>
            <input class="m90-field" name="adminPhone" inputmode="tel" [value]="adminForm().phone" (input)="editAdmin('phone', $event)" />
          </label>
          <div class="detail__actions detail__field--wide">
            @if (adminError()) { <p class="m90-error" role="alert">{{ 'errorAdmin' | t }}</p> }
            @if (adminCreated(); as created) {
              <p class="detail__saved" role="status">{{ 'adminCreated' | t }} {{ created }}</p>
            }
            <button class="m90-button" type="submit" [disabled]="creatingAdmin()">
              {{ creatingAdmin() ? ('saving' | t) : ('addAdmin' | t) }}
            </button>
          </div>
        </form>
      </section>

      <section class="m90-card detail__applicant">
        <h2>{{ 'applicantContact' | t }}</h2>
        <dl>
          <dt>{{ 'contactName' | t }}</dt>
          <dd>{{ c.contactName || '—' }}</dd>
          <dt>{{ 'contactEmail' | t }}</dt>
          <dd>{{ c.contactEmail || '—' }}</dd>
          <dt>{{ 'note' | t }}</dt>
          <dd>{{ c.note || '—' }}</dd>
        </dl>
        <p class="m90-hint">{{ 'readOnly' | t }}</p>
      </section>
    }
  `,
  styles: [
    `
      .detail__back { display: inline-block; margin-bottom: var(--m90-space-3); text-decoration: none; }
      .detail__head { display: flex; align-items: center; gap: var(--m90-space-4); margin-bottom: var(--m90-space-4); }
      .detail__head h1 { margin: 0; }
      .detail__mark { width: 64px; height: 64px; border-radius: var(--m90-radius); overflow: hidden; background: var(--m90-card); border: 1px solid var(--m90-divider); display: grid; place-items: center; flex: none; }
      .detail__logo { width: 100%; height: 100%; object-fit: cover; }
      .detail__fallback { font-weight: 700; color: var(--m90-primary); font-size: 20px; }
      .detail__status { margin-inline-start: auto; font-size: 13px; padding: 4px 10px; border-radius: 999px; background: var(--m90-primary-container); color: var(--m90-on-primary-container); }
      .detail__status[data-status='PENDING'] { background: #3a2f12; color: var(--m90-warning); }
      .detail__status[data-status='INACTIVE'] { background: #1b2620; color: var(--m90-text-hint); }
      .detail__form { display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: var(--m90-space-4); margin-bottom: var(--m90-space-4); }
      .detail__form h2 { grid-column: 1 / -1; }
      .detail__field { display: grid; gap: 6px; font-size: 14px; }
      .detail__field--wide { grid-column: 1 / -1; }
      .detail__field textarea { resize: vertical; font-family: inherit; }
      .detail__logo-row { display: flex; align-items: center; gap: var(--m90-space-3); flex-wrap: wrap; }
      .detail__upload { position: relative; overflow: hidden; }
      .detail__file { position: absolute; inset: 0; opacity: 0; cursor: pointer; }
      .detail__actions { display: flex; align-items: center; gap: var(--m90-space-3); }
      .detail__saved { color: var(--m90-primary); margin: 0; }
      .detail__pictures { margin-bottom: var(--m90-space-4); }
      .detail__picture-list { list-style: none; padding: 0; margin: 0; display: grid; gap: var(--m90-space-2); }
      .detail__picture { display: flex; align-items: center; gap: var(--m90-space-3); flex-wrap: wrap; }
      .detail__picture-thumb { width: 44px; height: 44px; border-radius: var(--m90-radius); overflow: hidden; background: var(--m90-card); border: 1px solid var(--m90-divider); display: grid; place-items: center; flex: none; }
      .detail__picture-thumb img { width: 100%; height: 100%; object-fit: cover; }
      .detail__picture-name { font-weight: 600; }
      .detail__picture-state { font-size: 13px; padding: 4px 10px; border-radius: 999px; background: var(--m90-primary-container); color: var(--m90-on-primary-container); }
      .detail__picture[data-state='replaced'] .detail__picture-state { background: #1b2620; color: var(--m90-text-hint); }
      .detail__picture[data-state='removed'] .detail__picture-state { background: #3a2f12; color: var(--m90-warning); }
      .detail__confirm { flex-basis: 100%; border-top: 1px solid var(--m90-divider); padding-top: var(--m90-space-2); display: grid; gap: 6px; }
      .detail__confirm p { margin: 0; }
      .detail__confirm-name { font-weight: 600; }
      .detail__admins { margin-bottom: var(--m90-space-4); }
      .detail__admin-list { list-style: none; padding: 0; margin: 0 0 var(--m90-space-4); display: grid; gap: var(--m90-space-2); }
      .detail__admin-list li { display: flex; align-items: center; gap: var(--m90-space-3); flex-wrap: wrap; }
      .detail__admin-name { font-weight: 600; }
      .detail__admin-form { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: var(--m90-space-3); border-top: 1px solid var(--m90-divider); padding-top: var(--m90-space-4); }
      .detail__applicant dl { display: grid; grid-template-columns: max-content 1fr; gap: 8px var(--m90-space-4); margin: 0 0 var(--m90-space-3); }
      .detail__applicant dt { color: var(--m90-text-hint); }
      .detail__applicant dd { margin: 0; }
    `,
  ],
})
export class ClubDetailComponent {
  private readonly api = inject(SuperAdminApi);
  private readonly route = inject(ActivatedRoute);
  private readonly language = inject(LanguageService);

  readonly club = signal<ClubSummary | null>(null);
  readonly form = signal<ClubForm>(toForm({}));
  private readonly snapshot = signal<string>('');
  readonly preview = signal<string | null>(null);
  readonly loading = signal(true);
  readonly error = signal<string | null>(null);
  readonly saving = signal(false);
  readonly saveError = signal(false);
  readonly saved = signal(false);
  readonly uploading = signal(false);
  readonly logoError = signal(false);

  readonly pictures = signal<ClubMedia[]>([]);
  readonly picturesLoading = signal(true);
  readonly confirming = signal<ClubMedia | null>(null);
  readonly takingDown = signal(false);
  readonly pictureError = signal(false);
  readonly pictureRemoved = signal(false);

  readonly admins = signal<ClubAdmin[]>([]);
  readonly adminsLoading = signal(true);
  readonly adminForm = signal({ fullName: '', email: '', phone: '' });
  readonly creatingAdmin = signal(false);
  readonly adminError = signal(false);
  readonly adminCreated = signal<string | null>(null);

  readonly dirty = computed(() => this.snapshot() !== '' && JSON.stringify(this.form()) !== this.snapshot());

  private readonly id = this.route.snapshot.paramMap.get('id') ?? '';

  constructor() {
    this.load();
    this.loadAdmins();
    this.loadPictures();
  }

  loadAdmins(): void {
    this.adminsLoading.set(true);
    this.api.admins(this.id).subscribe({
      next: (admins) => {
        this.admins.set(admins);
        this.adminsLoading.set(false);
      },
      error: () => this.adminsLoading.set(false),
    });
  }

  editAdmin(field: 'fullName' | 'email' | 'phone', event: Event): void {
    const value = (event.target as HTMLInputElement).value;
    this.adminForm.update((form) => ({ ...form, [field]: value }));
    this.adminError.set(false);
    this.adminCreated.set(null);
  }

  /// A new admin is a new person's account: the password is generated here, mailed to them, and
  /// never shown on this screen or returned by the API.
  addAdmin(event: Event): void {
    event.preventDefault();
    if (this.creatingAdmin()) return;
    const form = this.adminForm();
    if (!form.fullName.trim() || !form.email.trim()) return;
    this.creatingAdmin.set(true);
    this.adminError.set(false);
    this.api
      .createAdmin({
        clubId: this.id,
        fullName: form.fullName.trim(),
        email: form.email.trim(),
        phone: form.phone.trim() || null,
      })
      .subscribe({
        next: (admin) => {
          this.admins.update((admins) => [...admins, admin]);
          this.adminForm.set({ fullName: '', email: '', phone: '' });
          this.creatingAdmin.set(false);
          this.adminCreated.set(admin.email);
        },
        error: () => {
          this.creatingAdmin.set(false);
          this.adminError.set(true);
        },
      });
  }

  /// The club's pictures and what is drawn. "In use" comes from the API, which reads the club's own
  /// pointer: a replaced picture keeps its row and stays Active, so a reader that filtered on status
  /// would show every logo the club ever had as equally drawn.
  loadPictures(): void {
    this.picturesLoading.set(true);
    this.api.media(this.id).subscribe({
      next: (pictures) => {
        this.pictures.set(pictures);
        this.picturesLoading.set(false);
      },
      error: () => this.picturesLoading.set(false),
    });
  }

  surfaceKey(surface: string): string {
    return surface === 'ClubCover' ? 'pictureCover' : surface === 'ClubGallery' ? 'pictureGallery' : 'pictureLogo';
  }

  pictureState(picture: ClubMedia): string {
    if (picture.status === 'Removed') return 'removed';
    return picture.inUse ? 'in-use' : 'replaced';
  }

  pictureStateKey(picture: ClubMedia): string {
    const state = this.pictureState(picture);
    return state === 'removed' ? 'pictureRemoved' : state === 'in-use' ? 'pictureInUse' : 'pictureReplaced';
  }

  /// Nothing is taken down on one click: the confirm names the picture and says what happens to it.
  askRemove(picture: ClubMedia): void {
    this.pictureError.set(false);
    this.pictureRemoved.set(false);
    this.confirming.set(picture);
  }

  cancelRemove(): void {
    this.confirming.set(null);
  }

  /// The takedown is the pointer being cleared on the API side, so the list is redrawn from the answer
  /// rather than from hope: the row goes to Removed and stops claiming to be drawn.
  removePicture(picture: ClubMedia): void {
    if (this.takingDown()) return;
    this.takingDown.set(true);
    this.pictureError.set(false);
    this.api.takeDown(this.id, picture.id).subscribe({
      next: () => {
        this.pictures.update((pictures) =>
          pictures.map((p) =>
            p.id === picture.id ? { ...p, status: 'Removed', inUse: false, removedAt: new Date().toISOString() } : p,
          ),
        );
        if (picture.surface === 'ClubLogo') this.club.update((c) => (c ? { ...c, logoUrl: null } : c));
        this.confirming.set(null);
        this.takingDown.set(false);
        this.pictureRemoved.set(true);
      },
      error: () => {
        this.takingDown.set(false);
        this.pictureError.set(true);
      },
    });
  }

  load(): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.club(this.id).subscribe({
      next: (club) => {
        this.club.set(club);
        this.adopt(club);
        this.loading.set(false);
      },
      error: () => {
        this.error.set('errorGeneric');
        this.loading.set(false);
      },
    });
  }

  edit(field: 'name' | 'nameAr' | 'description' | 'addressLine' | 'city' | 'contactPhone' | 'status', event: Event): void {
    const value = (event.target as HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement).value;
    this.form.update((form) => ({ ...form, [field]: value }));
    this.saved.set(false);
    this.saveError.set(false);
  }

  editCommission(event: Event): void {
    const raw = (event.target as HTMLInputElement).value.trim();
    const parsed = raw === '' ? null : Number(raw);
    this.form.update((form) => ({ ...form, commissionRate: parsed === null || Number.isNaN(parsed) ? null : parsed }));
    this.saved.set(false);
    this.saveError.set(false);
  }

  save(event: Event): void {
    event.preventDefault();
    if (!this.dirty() || this.saving()) return;
    const form = this.form();
    const patch: UpdateClub = {
      name: form.name.trim(),
      nameAr: form.nameAr.trim(),
      description: form.description.trim(),
      addressLine: form.addressLine.trim(),
      city: form.city.trim(),
      contactPhone: form.contactPhone.trim(),
      status: form.status,
      commissionRate: form.commissionRate,
    };
    this.saving.set(true);
    this.saveError.set(false);
    this.api.update(this.id, patch).subscribe({
      next: (club) => {
        this.club.set(club);
        this.adopt(club);
        this.saving.set(false);
        this.saved.set(true);
      },
      error: () => {
        this.saving.set(false);
        this.saveError.set(true);
      },
    });
  }

  onLogo(event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;
    this.logoError.set(false);
    this.uploading.set(true);
    const local = URL.createObjectURL(file);
    this.preview.set(local);
    this.api.uploadLogo(this.id, file).subscribe({
      next: (club) => {
        this.club.set(club);
        this.uploading.set(false);
        URL.revokeObjectURL(local);
        this.preview.set(null);
        input.value = '';
      },
      error: () => {
        this.uploading.set(false);
        this.preview.set(null);
        URL.revokeObjectURL(local);
        this.logoError.set(true);
        input.value = '';
      },
    });
  }

  /// The route guard asks the screen before it lets go, so a half-typed edit is never lost by a
  /// stray click on the navigation.
  confirmLeave(): boolean {
    if (!this.dirty()) return true;
    return window.confirm(this.language.t('unsavedChanges'));
  }

  @HostListener('window:beforeunload', ['$event'])
  warnOnReload(event: BeforeUnloadEvent): void {
    if (this.dirty()) event.preventDefault();
  }

  statusKey(status: string): string {
    return status === 'ACTIVE' ? 'statusActive' : status === 'PENDING' ? 'statusPending' : 'statusInactive';
  }

  private adopt(club: ClubSummary): void {
    const form = toForm(club);
    this.form.set(form);
    this.snapshot.set(JSON.stringify(form));
  }
}
