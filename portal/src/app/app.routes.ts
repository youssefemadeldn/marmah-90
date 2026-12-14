import { Routes } from '@angular/router';
import { superAdminGuard } from './core/auth/super-admin.guard';
import { unsavedChangesGuard } from './core/auth/unsaved-changes.guard';

export const routes: Routes = [
  { path: '', pathMatch: 'full', redirectTo: 'clubs' },
  {
    path: 'login',
    loadComponent: () => import('./features/login/login.component').then((m) => m.LoginComponent),
  },
  {
    path: '',
    canActivate: [superAdminGuard],
    loadComponent: () => import('./features/shell/shell.component').then((m) => m.ShellComponent),
    children: [
      { path: 'clubs', loadComponent: () => import('./features/clubs/clubs.component').then((m) => m.ClubsComponent) },
      {
        path: 'clubs/:id',
        canDeactivate: [unsavedChangesGuard],
        loadComponent: () =>
          import('./features/clubs/club-detail.component').then((m) => m.ClubDetailComponent),
      },
      { path: 'requests', loadComponent: () => import('./features/requests/requests.component').then((m) => m.RequestsComponent) },
      { path: 'totals', loadComponent: () => import('./features/totals/totals.component').then((m) => m.TotalsComponent) },
    ],
  },
  { path: '**', redirectTo: 'clubs' },
];
