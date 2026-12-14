import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { map } from 'rxjs';
import { SessionService } from './session.service';

/// Only a SUPER_ADMIN gets past this. A reload has no access token yet, so the guard refreshes
/// first and restores the user; anything else lands on the sign-in screen.
export const superAdminGuard: CanActivateFn = () => {
  const session = inject(SessionService);
  const router = inject(Router);

  if (session.isSuperAdmin()) return true;

  return session.refresh().pipe(
    map((ok) => {
      if (!ok) return router.createUrlTree(['/login']);
      const user = session.restoreUser();
      return user?.role === 'SUPER_ADMIN' ? true : router.createUrlTree(['/login']);
    }),
  );
};
