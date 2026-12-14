import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { catchError, switchMap, throwError } from 'rxjs';
import { SessionService } from '../auth/session.service';

/// Attaches the bearer token, and on the first 401 asks for one refresh and replays the request
/// once. A second 401 is the session's end: the caller sees it, and the guard sends the person to
/// the sign-in screen.
export const authInterceptor: HttpInterceptorFn = (request, next) => {
  const session = inject(SessionService);
  const token = session.token();
  const authorized = token
    ? request.clone({ setHeaders: { Authorization: `Bearer ${token}` } })
    : request;

  return next(authorized).pipe(
    catchError((error: unknown) => {
      if (!(error instanceof HttpErrorResponse) || error.status !== 401 || request.url.endsWith('/auth/login')) {
        return throwError(() => error);
      }
      return session.refresh().pipe(
        switchMap((ok) => {
          if (!ok) return throwError(() => error);
          const fresh = session.token();
          return next(request.clone({ setHeaders: { Authorization: `Bearer ${fresh}` } }));
        }),
      );
    }),
  );
};
